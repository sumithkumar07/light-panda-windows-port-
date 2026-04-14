// Copyright (C) 2023-2025  Lightpanda (Selecy SAS)
//
// Francis Bouvier <francis@lightpanda.io>
// Pierre Tachoire <pierre@lightpanda.io>
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU Affero General Public License as
// published by the Free Software Foundation, either version 3 of the
// License, or (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU Affero General Public License for more details.
//
// You should have received a copy of the GNU Affero General Public License
// along with this program.  If not, see <https://www.gnu.org/licenses/>.
const std = @import("std");

const js = @import("js.zig");
const v8_mod = @import("v8");
const v8 = v8_mod.c;

const Platform = @This();
handle: *v8.Platform,

pub fn init() !Platform {
    const icu_path = if (@import("builtin").os.tag == .windows) blk: {
        var buffer: [std.fs.max_path_bytes]u8 = undefined;
        const exe_dir = std.fs.selfExeDirPath(&buffer) catch break :blk null;
        break :blk std.fs.path.joinZ(std.heap.c_allocator, &.{ exe_dir, "icudtl.dat" }) catch null;
    } else null;

    const initialized = if (icu_path) |p| blk: {
        const ok = v8_mod.initV8ICUWithPath(p);
        std.heap.c_allocator.free(p);
        break :blk ok;
    } else v8_mod.initV8ICU();

    if (!initialized) {
        return error.FailedToInitializeICU;
    }
    // 0 - threadpool size, 0 == let v8 decide
    // 1 - idle_task_support, 1 == enabled
    const handle = v8.v8__Platform__NewDefaultPlatform(0, 1).?;
    v8.v8__V8__InitializePlatform(handle);
    v8.v8__V8__Initialize();
    return .{ .handle = handle };
}

pub fn deinit(self: Platform) void {
    _ = v8.v8__V8__Dispose();
    v8.v8__V8__DisposePlatform();
    v8.v8__Platform__DELETE(self.handle);
}
