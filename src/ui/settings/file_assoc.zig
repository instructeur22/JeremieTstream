const fileassoc = @import("../settings_fileassoc.zig");
const i18n = @import("../../core/i18n.zig");
const settings = @import("../settings.zig");
const sectionHeader = settings.sectionHeader;

pub fn renderFileAssocTab() void {
    sectionHeader(i18n.t(.fa_title), i18n.t(.fa_desc), 70, @src());
    fileassoc.render();
}
