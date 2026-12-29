//! Pure detection and filtering for French audio/subtitle release tags.
//! Token-bounded so ordinary words ("Africa", "over", "framework") never match.
const std = @import("std");

pub const AudioTag = enum(u8) {
    none = 0,
    vf = 1,
    multi = 2,
    vostfr = 3,

    pub fn label(self: AudioTag) ?[]const u8 {
        return switch (self) {
            .none => null,
            .vf => "VF",
            .multi => "MULTI",
            .vostfr => "VOSTFR",
        };
    }

    pub fn isFrench(self: AudioTag) bool {
        return self != .none;
    }
};

pub const Filter = enum(u8) {
    all = 0,
    any_fr = 1,
    vf = 2,
    multi = 3,
    vostfr = 4,
};

fn isSep(ch: u8) bool {
    return !std.ascii.isAlphanumeric(ch);
}

fn tokenEq(tok: []const u8, comptime target: []const u8) bool {
    return std.ascii.eqlIgnoreCase(tok, target);
}

/// Classify a release name by its French audio/subtitle tokens.
/// `MULTI` wins when paired with `FRENCH`/`VF` so users know both VF and VO exist.
pub fn detect(name: []const u8) AudioTag {
    var has_multi = false;
    var has_vf = false;
    var has_vostfr = false;

    var i: usize = 0;
    while (i < name.len) {
        while (i < name.len and isSep(name[i])) : (i += 1) {}
        const start = i;
        while (i < name.len and !isSep(name[i])) : (i += 1) {}
        const tok = name[start..i];
        if (tok.len < 2 or tok.len > 12) continue;

        if (tokenEq(tok, "MULTI") or tokenEq(tok, "MULTILANG") or tokenEq(tok, "MULTILANGUAGE")) {
            has_multi = true;
        } else if (tokenEq(tok, "TRUEFRENCH") or tokenEq(tok, "FRENCH") or
            tokenEq(tok, "VFF") or tokenEq(tok, "VFI") or tokenEq(tok, "VFQ") or
            tokenEq(tok, "VFB") or tokenEq(tok, "VF"))
        {
            has_vf = true;
        } else if (tokenEq(tok, "VOSTFR") or tokenEq(tok, "SUBFRENCH") or
            tokenEq(tok, "FRSUB") or tokenEq(tok, "STFR"))
        {
            has_vostfr = true;
        }
    }

    if (has_multi) return .multi;
    if (has_vf) return .vf;
    if (has_vostfr) return .vostfr;
    return .none;
}

pub fn matchesFilter(tag: AudioTag, filter: Filter) bool {
    return switch (filter) {
        .all => true,
        .any_fr => tag != .none,
        .vf => tag == .vf or tag == .multi,
        .multi => tag == .multi,
        .vostfr => tag == .vostfr,
    };
}

test "detects VF, MULTI and VOSTFR tokens without false positives" {
    try std.testing.expectEqual(AudioTag.vf, detect("Dune.Part.Two.2024.TRUEFRENCH.1080p.WEB.x264"));
    try std.testing.expectEqual(AudioTag.vf, detect("Avatar (2022) VFF 2160p BluRay"));
    try std.testing.expectEqual(AudioTag.vf, detect("Film.FRENCH.720p.mkv"));
    try std.testing.expectEqual(AudioTag.vf, detect("Film [VF] 1080p"));
    try std.testing.expectEqual(AudioTag.multi, detect("Inception.2010.MULTi.TRUEFRENCH.1080p.BluRay"));
    try std.testing.expectEqual(AudioTag.multi, detect("Show.S01E01.MULTI.1080p.WEB-DL"));
    try std.testing.expectEqual(AudioTag.vostfr, detect("Anime.E04.VOSTFR.1080p.CR.WEB-DL"));
    try std.testing.expectEqual(AudioTag.vostfr, detect("Series.S02E01.SUBFRENCH.720p"));
    try std.testing.expectEqual(AudioTag.none, detect("Africa.Framework.2024.1080p.BluRay"));
    try std.testing.expectEqual(AudioTag.none, detect("Breaking.Bad.S01E01.1080p.ENG.x265"));
    try std.testing.expectEqual(AudioTag.none, detect("The.Matrix.1999.REMASTERED.1080p"));
}

test "matchesFilter treats MULTI as valid for VF and any_fr" {
    try std.testing.expect(matchesFilter(.vf, .vf));
    try std.testing.expect(matchesFilter(.multi, .vf));
    try std.testing.expect(!matchesFilter(.vostfr, .vf));
    try std.testing.expect(matchesFilter(.vostfr, .vostfr));
    try std.testing.expect(matchesFilter(.vostfr, .any_fr));
    try std.testing.expect(!matchesFilter(.none, .any_fr));
    try std.testing.expect(matchesFilter(.none, .all));
}
