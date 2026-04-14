const std = @import("std");
const posix = std.posix;
const net = std.net;
const builtin = @import("builtin");

pub const Wakeup = struct {
    fds: [2]posix.fd_t,

    pub fn init() !Wakeup {
        if (builtin.os.tag == .windows) {
            return initSocketPair();
        } else {
            const fds = try posix.pipe2(.{ .NONBLOCK = true, .CLOEXEC = true });
            return .{ .fds = fds };
        }
    }

    pub fn deinit(self: *Wakeup) void {
        posix.close(self.fds[0]);
        posix.close(self.fds[1]);
    }

    fn initSocketPair() !Wakeup {
        const listener = try posix.socket(posix.AF.INET, posix.SOCK.STREAM, posix.IPPROTO.TCP);
        defer posix.close(listener);

        try posix.setsockopt(listener, posix.SOL.SOCKET, posix.SO.REUSEADDR, &std.mem.toBytes(@as(c_int, 1)));

        const addr = net.Address.initIp4(.{ 127, 0, 0, 1 }, 0);
        try posix.bind(listener, &addr.any, addr.getOsSockLen());
        try posix.listen(listener, 1);

        var bound_addr: net.Address = undefined;
        var addr_len: posix.socklen_t = @sizeOf(posix.sockaddr.in);
        try posix.getsockname(listener, &bound_addr.any, &addr_len);

        const client = try posix.socket(posix.AF.INET, posix.SOCK.STREAM, posix.IPPROTO.TCP);
        errdefer posix.close(client);
        if (builtin.os.tag == .windows) {
            var mode: u32 = 1;
            const win = std.os.windows;
            if (win.ws2_32.ioctlsocket(client, win.ws2_32.FIONBIO, &mode) == win.ws2_32.SOCKET_ERROR) {
                return error.SystemResources;
            }
        } else {
            try posix.setNonblock(client, true);
        }

        const connect_result = posix.connect(client, &bound_addr.any, bound_addr.getOsSockLen());
        if (connect_result) |_| {} else |err| {
            if (err != error.WouldBlock) return err;
        }

        const server = try posix.accept(listener, null, null, posix.SOCK.NONBLOCK);
        errdefer posix.close(server);

        // Ensure connected
        var pollfds = [_]posix.pollfd{.{ .fd = client, .events = posix.POLL.OUT, .revents = 0 }};
        _ = try posix.poll(&pollfds, 100);

        return .{ .fds = .{ server, client } };
    }

    pub fn notify(self: *const Wakeup) void {
        _ = posix.write(self.fds[1], &.{1}) catch {};
    }

    pub fn drain(self: *const Wakeup) void {
        var buf: [64]u8 = undefined;
        while (true) {
            _ = posix.read(self.fds[0], &buf) catch break;
        }
    }

    pub fn readerFd(self: *const Wakeup) posix.fd_t {
        return self.fds[0];
    }
};
