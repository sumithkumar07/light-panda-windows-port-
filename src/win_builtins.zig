const std = @import("std");
const math = std.math;

// These routines are needed when bundle_compiler_rt = false
// because they are missing from the MSVC runtime but are needed by Zig's f128 math.

export fn roundq(x_: f128) callconv(.c) f128 {
    const f128_toint = 1.0 / math.floatEps(f128);

    var x = x_;
    const u: u128 = @bitCast(x);
    const e = (u >> 112) & 0x7FFF;
    var y: f128 = undefined;

    if (e >= 0x3FFF + 112) {
        return x;
    }
    if (u >> 127 != 0) {
        x = -x;
    }
    if (e < 0x3FFF - 1) {
        return 0 * @as(f128, @bitCast(u));
    }

    y = x + f128_toint - f128_toint - x;
    if (y > 0.5) {
        y = y + x - 1;
    } else if (y <= -0.5) {
        y = y + x + 1;
    } else {
        y = y + x;
    }

    if (u >> 127 != 0) {
        return -y;
    } else {
        return y;
    }
}

export fn floorq(x: f128) callconv(.c) f128 {
    const f128_toint = 1.0 / math.floatEps(f128);
    const u: u128 = @bitCast(x);
    const e = (u >> 112) & 0x7FFF;

    if (e >= 0x3FFF + 112 or x == 0) return x;

    const y = x + f128_toint - f128_toint;
    if (y > x) return y - 1;
    return y;
}

export fn ceilq(x: f128) callconv(.c) f128 {
    return -floorq(-x);
}

export fn truncq(x: f128) callconv(.c) f128 {
    const u: u128 = @bitCast(x);
    const e = (u >> 112) & 0x7FFF;

    if (e >= 0x3FFF + 112 or x == 0) return x;

    if (x < 0) return ceilq(x);
    return floorq(x);
}
