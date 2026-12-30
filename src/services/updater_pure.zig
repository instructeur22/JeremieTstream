//! Stable release selection and notification policy; no network or filesystem.
const std = @import("std");
const Field = @import("wallpapers_pure.zig").Field;
pub const repo = "instructeur22/JeremieTstream";
pub const Platform = enum { mac_arm64, mac_intel, windows, linux };
pub const Mode = enum { bundle, installer, website };
pub const ParsedVersion = struct {
    major: u64,
    minor: u64,
    patch: u64,
    /// Optional fork revision suffix `-jt<N>` (0 = base release, >=1 = fork release).
    jt: u64 = 0,
    pub fn order(a: ParsedVersion, b: ParsedVersion) std.math.Order {
        if (a.major != b.major) return std.math.order(a.major, b.major);
        if (a.minor != b.minor) return std.math.order(a.minor, b.minor);
        if (a.patch != b.patch) return std.math.order(a.patch, b.patch);
        return std.math.order(a.jt, b.jt);
    }
};
pub const Release = struct {
    tag_name: []const u8,
    draft: bool = false,
    prerelease: bool = false,
    assets: []const struct {
        name: []const u8,
        browser_download_url: []const u8,
        size: u64 = 0,
        digest: ?[]const u8 = null,
    },
};
pub const Selection = struct {
    version: Field(64) = .{},
    asset: Field(160) = .{},
    url: Field(1024) = .{},
    sha256: Field(64) = .{},
    sums: Field(1024) = .{},
    mode: Mode = .website,
    size: u64 = 0,
};
pub fn version(tag: []const u8) ?ParsedVersion {
    const value = if (tag.len > 0 and (tag[0] == 'v' or tag[0] == 'V')) tag[1..] else tag;
    if (value.len == 0 or value.len > 63) return null;
    var base = value;
    var jt: u64 = 0;
    if (std.mem.indexOfScalar(u8, value, '-')) |dash| {
        base = value[0..dash];
        const suffix = value[dash + 1 ..];
        const digits = std.mem.cutPrefix(u8, suffix, "jt") orelse return null;
        if (digits.len == 0) return null;
        for (digits) |ch| if (!std.ascii.isDigit(ch)) return null;
        jt = std.fmt.parseUnsigned(u64, digits, 10) catch return null;
        if (jt == 0) return null;
    }
    const parsed = std.SemanticVersion.parse(base) catch return null;
    if (parsed.pre != null or parsed.build != null) return null;
    return .{ .major = parsed.major, .minor = parsed.minor, .patch = parsed.patch, .jt = jt };
}
pub fn newer(current: []const u8, tag: []const u8) bool {
    const a = version(current) orelse return false;
    const b = version(tag) orelse return false;
    return a.order(b) == .lt;
}
fn validURL(tag: []const u8, name: []const u8, url: []const u8) bool {
    var expected: [1400]u8 = undefined;
    const exact = std.fmt.bufPrint(&expected, "https://github.com/{s}/releases/download/{s}/{s}", .{ repo, tag, name }) catch return false;
    return std.mem.eql(u8, url, exact);
}
fn sha256Hex(digest: []const u8) ?[]const u8 {
    const hex = std.mem.cutPrefix(u8, digest, "sha256:") orelse return null;
    if (hex.len != 64) return null;
    for (hex) |ch| if (!std.ascii.isHex(ch)) return null;
    return hex;
}
pub fn select(allocator: std.mem.Allocator, payload: []const u8, current: []const u8, platform: Platform, bundle_install: bool, out: *Selection) bool {
    const doc = std.json.parseFromSlice(Release, allocator, payload, .{ .ignore_unknown_fields = true }) catch return false;
    defer doc.deinit();
    const r = doc.value;
    if (r.draft or r.prerelease or !newer(current, r.tag_name)) return false;
    const v = std.mem.trimStart(u8, r.tag_name, "vV");
    out.* = .{};
    out.version.set(v);
    var name: [160]u8 = undefined;
    const wanted = switch (platform) {
        .mac_arm64 => std.fmt.bufPrint(&name, "Opal-{s}-macos-arm64.{s}", .{ v, if (bundle_install) "app.zip" else "dmg" }),
        .mac_intel => std.fmt.bufPrint(&name, "Opal-{s}-macos-x86_64.{s}", .{ v, if (bundle_install) "app.zip" else "dmg" }),
        .windows => std.fmt.bufPrint(&name, "JeremieTstream-{s}-windows-x86_64.msi", .{v}),
        .linux => std.fmt.bufPrint(&name, "", .{}),
    } catch return false;
    for (r.assets) |asset| {
        if (!validURL(r.tag_name, asset.name, asset.browser_download_url) or asset.browser_download_url.len > 1024) continue;
        if (std.mem.eql(u8, asset.name, "SHA256SUMS.txt")) out.sums.set(asset.browser_download_url);
        if (wanted.len > 0 and std.mem.eql(u8, asset.name, wanted) and asset.size <= 512 * 1024 * 1024) {
            out.asset.set(asset.name);
            out.url.set(asset.browser_download_url);
            out.size = asset.size;
            out.sha256.set(sha256Hex(asset.digest orelse "") orelse "");
        }
    }
    if (out.url.len > 0 and (out.sha256.len > 0 or out.sums.len > 0)) out.mode = if (bundle_install and (platform == .mac_arm64 or platform == .mac_intel)) .bundle else .installer;
    return true;
}
pub const Notice = struct {
    announced: Field(64) = .{},
    visible: bool = false,
    pub fn offer(self: *Notice, tag: []const u8, manual: bool) void {
        if (manual or !std.mem.eql(u8, self.announced.text(), tag)) self.visible = true;
        self.announced.set(tag);
    }
    pub fn dismiss(self: *Notice) void {
        self.visible = false;
    }
};
test "update version comparison rejects old malformed and prerelease versions" {
    try std.testing.expect(newer("0.9.2", "v0.10.0"));
    try std.testing.expect(newer("0.9.10", "v0.9.10-jt1"));
    try std.testing.expect(newer("0.9.10-jt3", "v0.9.10-jt4"));
    try std.testing.expect(newer("0.9.10-jt4", "v0.9.10-jt10"));
    try std.testing.expect(newer("0.9.10-jt10", "v0.9.11"));
    try std.testing.expect(!newer("0.9.10-jt4", "v0.9.10-jt4"));
    try std.testing.expect(!newer("0.9.10-jt4", "v0.9.10-jt3"));
    try std.testing.expect(!newer("0.9.10-jt1", "v0.9.10"));
    try std.testing.expect(!newer("0.9.2", "v0.9.1"));
    try std.testing.expect(!newer("0.9.2", "v0.9.3-beta"));
    try std.testing.expect(!newer("0.9.10", "v0.9.10-jt"));
    try std.testing.expect(!newer("0.9.10", "v0.9.10-jt0"));
    try std.testing.expect(!newer("0.9.10", "v0.9.10-jt4a"));
    try std.testing.expect(!newer("0.9.2", "v../update"));
    try std.testing.expect(!newer("0.9.2", "vv0.9.3"));
}
test "exact native archive and checksum belong to the same stable release" {
    const json =
        \\{"tag_name":"v0.9.3","assets":[{"name":"Opal-0.9.3-macos-arm64.app.zip","browser_download_url":"https://github.com/instructeur22/JeremieTstream/releases/download/v0.9.3/Opal-0.9.3-macos-arm64.app.zip","size":123},{"name":"SHA256SUMS.txt","browser_download_url":"https://github.com/instructeur22/JeremieTstream/releases/download/v0.9.3/SHA256SUMS.txt"}]}
    ;
    var s: Selection = undefined;
    try std.testing.expect(select(std.testing.allocator, json, "0.9.2", .mac_arm64, true, &s));
    try std.testing.expectEqual(Mode.bundle, s.mode);
    try std.testing.expect(select(std.testing.allocator, json, "0.9.2", .linux, false, &s));
    try std.testing.expectEqual(Mode.website, s.mode);
    try std.testing.expect(!select(std.testing.allocator, json, "0.9.3", .mac_arm64, true, &s));
    var notice: Notice = .{};
    notice.offer("0.9.3", false);
    try std.testing.expect(notice.visible);
    notice.dismiss();
    notice.offer("0.9.3", false);
    try std.testing.expect(!notice.visible);
    notice.offer("0.9.3", true);
    try std.testing.expect(notice.visible);
}
test "update selection refuses foreign hosts wrong architecture and unverified assets" {
    const payloads = [_][]const u8{
        \\{"tag_name":"v0.9.3","assets":[{"name":"Opal-0.9.3-macos-arm64.app.zip","browser_download_url":"https://evil.example/Opal-0.9.3-macos-arm64.app.zip"},{"name":"SHA256SUMS.txt","browser_download_url":"https://github.com/instructeur22/JeremieTstream/releases/download/v0.9.3/SHA256SUMS.txt"}]}
        ,
        \\{"tag_name":"v0.9.3","assets":[{"name":"Opal-0.9.3-macos-arm64.app.zip","browser_download_url":"https://github.com/OpalPlayer/OpalPlayer/releases/download/v0.9.3/Opal-0.9.3-macos-arm64.app.zip"},{"name":"SHA256SUMS.txt","browser_download_url":"https://github.com/instructeur22/JeremieTstream/releases/download/v0.9.3/SHA256SUMS.txt"}]}
        ,
        \\{"tag_name":"v0.9.3","assets":[{"name":"Opal-0.9.3-macos-x86_64.app.zip","browser_download_url":"https://github.com/instructeur22/JeremieTstream/releases/download/v0.9.3/Opal-0.9.3-macos-x86_64.app.zip"}]}
        ,
        \\{"tag_name":"v0.9.3","assets":[{"name":"Opal-0.9.3-macos-arm64.app.zip","browser_download_url":"https://github.com/instructeur22/JeremieTstream/releases/download/v0.9.3/Opal-0.9.3-macos-arm64.app.zip"}]}
        ,
    };
    for (payloads) |payload| {
        var selected: Selection = undefined;
        try std.testing.expect(select(std.testing.allocator, payload, "0.9.2", .mac_arm64, true, &selected));
        try std.testing.expectEqual(Mode.website, selected.mode);
    }
    var selected: Selection = undefined;
    try std.testing.expect(!select(std.testing.allocator, "{\"tag_name\":\"v0.9.3\",\"prerelease\":true,\"assets\":[]}", "0.9.2", .mac_arm64, true, &selected));
}

test "GitHub asset digest supports update while the checksum manifest is unavailable" {
    const payload =
        \\{"tag_name":"v0.9.10-jt4","assets":[{"name":"JeremieTstream-0.9.10-jt4-windows-x86_64.msi","browser_download_url":"https://github.com/instructeur22/JeremieTstream/releases/download/v0.9.10-jt4/JeremieTstream-0.9.10-jt4-windows-x86_64.msi","size":98411145,"digest":"sha256:bd009ad47aaf31be823b2e195a732f7c80a19fb6d8b1b3b59eb677489acfe50c"}]}
    ;
    var selected: Selection = undefined;
    try std.testing.expect(select(std.testing.allocator, payload, "0.9.10", .windows, false, &selected));
    try std.testing.expectEqual(Mode.installer, selected.mode);
    try std.testing.expectEqualStrings("JeremieTstream-0.9.10-jt4-windows-x86_64.msi", selected.asset.text());
    try std.testing.expectEqualStrings("bd009ad47aaf31be823b2e195a732f7c80a19fb6d8b1b3b59eb677489acfe50c", selected.sha256.text());
    for ([_][]const u8{ "md5:c39d50cb825de38813b76a25682d8cad5", "sha256:abc", "sha256:gggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggggg" }) |invalid| {
        try std.testing.expect(sha256Hex(invalid) == null);
    }
}
