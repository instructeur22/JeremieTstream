const dvui = @import("dvui");
const icons = @import("icons");
const brands = @import("../brands.zig");
const components = @import("../components.zig");
const state = @import("../../core/state.zig");
const brand_info = @import("../../core/brand.zig");
const i18n = @import("../../core/i18n.zig");
const theme = @import("../theme.zig");
const settings = @import("../settings.zig");
const labelText = settings.labelText;
const openExternal = settings.openExternal;
const sectionHeader = settings.sectionHeader;

/// About-section link chip: icon + label, opens `url` externally on click.
fn aboutLink(id: usize, icon: []const u8, label: []const u8, url: []const u8, icon_color: dvui.Color) void {
    var chip = dvui.box(@src(), .{ .dir = .horizontal }, .{
        .id_extra = id,
        .background = true,
        .color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_surface),
        .corners = dvui.CornerRect.all(theme.radius.pill),
        .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
        .margin = .{ .x = 0, .y = theme.spacing.xxs, .w = theme.spacing.sm, .h = theme.spacing.xxs },
        .gravity_y = 0.5,
    });
    defer chip.deinit();
    var hovered = false;
    const clicked = dvui.clicked(chip.data(), .{ .hovered = &hovered });
    if (hovered) chip.data().options.color_fill = @import("../color_compat.zig").wrap(theme.colors.bg_hover);
    chip.drawBackground();

    dvui.icon(@src(), "about-link", icon, .{}, .{
        .id_extra = id,
        .color_text = @import("../color_compat.zig").wrap(icon_color),
        .min_size_content = .{ .w = 13, .h = 13 },
        .gravity_y = 0.5,
        .margin = .{ .x = 0, .y = 0, .w = theme.spacing.xs, .h = 0 },
    });
    _ = dvui.label(@src(), "{s}", .{label}, .{
        .id_extra = id,
        .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
        .gravity_y = 0.5,
    });

    if (clicked) openExternal(url);
}
pub fn renderAboutTab() void {
    // Extracted from the Playback tab into its own page. btn_* mirror the
    // Playback tab's local button tokens the block references.
    const btn_inactive = theme.colors.bg_elevated;

    // ── About / Updater ── (no card chrome; whitespace + the brand row)
    sectionHeader(i18n.t(.settings_tab_about), i18n.t(.about_desc), 25, @src());
    {
        const updater = @import("../../services/updater.zig");
        const update = updater.snapshot();
        var card = dvui.box(@src(), .{ .dir = .vertical }, .{
            .expand = .horizontal,
            .margin = .{ .x = 0, .y = 0, .w = 0, .h = theme.spacing.sm },
        });
        defer card.deinit();

        // Logo / wordmark row.
        {
            var brand = dvui.box(@src(), .{ .dir = .horizontal }, .{
                .expand = .horizontal,
                .margin = .{ .x = 0, .y = 0, .w = 0, .h = theme.spacing.sm },
            });
            defer brand.deinit();

            // The Opal gem (assets/logo.svg → embedded PNG), not a stock glyph.
            _ = dvui.image(@src(), .{
                .source = .{ .imageFile = .{ .bytes = @embedFile("../opal_logo_64.png"), .name = "opal-about" } },
            }, .{
                .min_size_content = .{ .w = 28, .h = 28 },
                .max_size_content = .{ .w = 28, .h = 28 },
                .gravity_y = 0.5,
                .margin = .{ .x = 0, .y = 0, .w = theme.spacing.sm, .h = 0 },
            });
            // Wordmark — display font (22).
            var wmf = dvui.themeGet().font_body;
            wmf.size = theme.font_size.display;
            _ = dvui.label(@src(), "{s}", .{brand_info.name}, .{
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
                .font = wmf,
                .gravity_y = 0.5,
            });
            // Tagline.
            _ = dvui.label(@src(), "{s}", .{i18n.t(.about_tagline)}, .{
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
                .gravity_y = 0.5,
                .margin = .{ .x = theme.spacing.sm, .y = 0, .w = 0, .h = 0 },
            });
        }

        // Positioning line + the short pitch (mirrors the README hero).
        _ = dvui.label(@src(), "{s}", .{i18n.t(.about_pitch_1)}, .{
            .id_extra = 2505,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
            .margin = .{ .x = 0, .y = 0, .w = 0, .h = theme.spacing.xxs },
        });
        _ = dvui.label(@src(), "{s}", .{i18n.t(.about_pitch_2)}, .{
            .id_extra = 2506,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
            .margin = .{ .x = 0, .y = 0, .w = 0, .h = theme.spacing.sm },
        });

        // Version row
        {
            var row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .horizontal });
            defer row.deinit();
            _ = dvui.label(@src(), "{s}", .{i18n.t(.about_version)}, .{ .color_text = @import("../color_compat.zig").wrap(labelText()), .gravity_y = 0.5 });
            _ = dvui.label(@src(), "  v{s}", .{updater.APP_VERSION}, .{ .id_extra = 2510, .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary), .gravity_y = 0.5 });
            {
                var spacer = dvui.box(@src(), .{}, .{ .expand = .horizontal });
                spacer.deinit();
            }
            if (update.is_checking) {
                _ = dvui.label(@src(), "{s}", .{i18n.t(.about_checking)}, .{ .id_extra = 2511, .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary), .gravity_y = 0.5 });
                components.pollRefresh(100_000);
            } else if (dvui.button(@src(), i18n.t(.about_check_updates), .{}, .{
                .id_extra = 2512,
                .color_fill = @import("../color_compat.zig").wrap(btn_inactive),
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
                .border = dvui.Rect.all(0),
                .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
                .corners = theme.dims.rad_md,
            })) {
                updater.checkAsync();
            }
        }

        // The first-run welcome remains available after setup from About.
        {
            var row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .id_extra = 2520, .expand = .horizontal });
            defer row.deinit();
            _ = dvui.label(@src(), "{s}", .{i18n.t(.about_welcome_guide)}, .{ .id_extra = 2521, .color_text = @import("../color_compat.zig").wrap(labelText()), .gravity_y = 0.5 });
            {
                var spacer = dvui.box(@src(), .{}, .{ .id_extra = 2522, .expand = .horizontal });
                spacer.deinit();
            }
            if (dvui.button(@src(), i18n.t(.about_replay_guide), .{}, .{
                .id_extra = 2523,
                .color_fill = @import("../color_compat.zig").wrap(btn_inactive),
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_primary),
                .border = dvui.Rect.all(0),
                .padding = .{ .x = theme.spacing.md, .y = theme.spacing.xs, .w = theme.spacing.md, .h = theme.spacing.xs },
                .corners = theme.dims.rad_md,
            })) {
                @import("../onboarding.zig").replay();
            }
        }

        // Credits line — who built it, under what terms.
        _ = dvui.label(@src(), "{s}", .{i18n.t(.about_credits_author)}, .{
            .id_extra = 2530,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
            .margin = .{ .x = 0, .y = theme.spacing.xs, .w = 0, .h = 0 },
        });

        // Real links — GitHub, license, and the donate pair. Each opens in
        // the system browser (the old pills here were dead decorations).
        components.divider();
        {
            var links = dvui.flexbox(@src(), .{ .justify_content = .start }, .{
                .expand = .horizontal,
                .margin = .{ .x = 0, .y = theme.spacing.xs, .w = 0, .h = 0 },
            });
            defer links.deinit();
            aboutLink(2540, brands.icon(.github), "GitHub", brand_info.repo_url, theme.colors.text_secondary);
            aboutLink(2541, icons.tvg.lucide.scale, i18n.t(.about_license), "https://www.gnu.org/licenses/gpl-3.0.html", theme.colors.text_secondary);
            aboutLink(2542, icons.tvg.lucide.heart, i18n.t(.about_donate_paypal), "https://paypal.me/palashCoder", theme.colors.danger);
            aboutLink(2543, icons.tvg.lucide.coffee, i18n.t(.about_kofi), "https://ko-fi.com/debpalash", theme.colors.warning);
        }
        // Sponsors keep Opal free — no telemetry to monetize, no accounts to
        // upsell. Donations above are the whole business model.
        _ = dvui.label(@src(), "{s}", .{i18n.t(.about_sponsors)}, .{
            .id_extra = 2545,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
            .margin = .{ .x = 0, .y = theme.spacing.xxs, .w = 0, .h = 0 },
        });

        // Credits — the shoulders this stands on, plus TMDB's required notice.
        components.divider();
        _ = dvui.label(@src(), "{s}", .{i18n.t(.about_built_with)}, .{
            .id_extra = 2546,
            .color_text = @import("../color_compat.zig").wrap(theme.colors.text_secondary),
        });
        {
            var tmdb_tl = dvui.textLayout(@src(), .{ .break_lines = true }, .{
                .id_extra = 2547,
                .expand = .horizontal,
                .background = false,
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
                .margin = .{ .x = 0, .y = theme.spacing.xxs, .w = 0, .h = theme.spacing.xs },
            });
            tmdb_tl.addText(i18n.t(.about_tmdb_notice), .{
                .color_text = @import("../color_compat.zig").wrap(theme.colors.text_tertiary),
            });
            tmdb_tl.deinit();
        }

        const auto_check_before = state.app.auto_check_updates;
        components.toggleRow(@src(), i18n.t(.about_auto_updates), i18n.t(.about_auto_updates_desc), &state.app.auto_check_updates);
        if (auto_check_before != state.app.auto_check_updates) state.markConfigDirty();
        if (update.has_update) {
            components.divider();
            var upd_buf: [128]u8 = undefined;
            _ = dvui.label(@src(), "{s}", .{i18n.tf(&upd_buf, .about_update_available, &.{update.latestTag()})}, .{ .color_text = .{ .color = theme.colors.text_primary } }); // the button below carries the accent
            if (components.actionButton(@src(), if (update.is_ready) i18n.t(.about_update_ready) else if (update.is_downloading) i18n.t(.about_show_download) else i18n.t(.about_view_update), .primary, 2522)) updater.show();
        } else if (update.last_check_ts > 0 and !update.is_checking and update.last_error_len == 0) {
            components.bodyText(@src(), i18n.t(.about_up_to_date), theme.colors.success);
        }
        if (update.last_error_len > 0) components.bodyText(@src(), update.lastError(), theme.colors.warning);
    }
}
