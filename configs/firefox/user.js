/* ThisForOldPc Firefox defaults.
 *
 * Firefox reads this file on every start and overwrites the matching entries
 * in prefs.js, so it is safe to redeploy on a rerun. It only turns on the
 * custom stylesheet and locks the dark palette; it does not touch bookmarks,
 * history, logins or sync.
 *
 * The chrome/ directory next to the profile holds userChrome.css (browser UI)
 * and userContent.css (about: pages). Both are plain CSS, no theme add-on.
 */

/* Load userChrome.css / userContent.css. Firefox ships this off. */
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);

/* Dark UI, matching darkmatter red. 0 means dark for both content and chrome. */
user_pref("ui.systemUsesDarkTheme", 1);
user_pref("browser.theme.content-theme", 0);
user_pref("browser.theme.toolbar-theme", 0);
user_pref("layout.css.prefers-color-scheme.content-override", 0);
user_pref("devtools.theme", "dark");

/* Compact chrome: this is a 768p-class desktop with a 24px dwm bar. */
user_pref("browser.uidensity", 1);
user_pref("browser.compactmode.show", true);
user_pref("browser.tabs.inTitlebar", 1);
user_pref("browser.toolbars.bookmarks.visibility", "never");
user_pref("browser.tabs.firefox-view", false);

/* A quiet start page and no sponsored tiles on an old machine. */
user_pref("browser.startup.page", 0);
user_pref("browser.startup.homepage", "about:blank");
user_pref("browser.newtabpage.enabled", false);
user_pref("browser.newtabpage.activity-stream.showSponsored", false);
user_pref("browser.newtabpage.activity-stream.showSponsoredTopSites", false);
user_pref("browser.newtabpage.activity-stream.feeds.section.topstories", false);
user_pref("browser.newtabpage.activity-stream.feeds.snippets", false);
user_pref("browser.urlbar.suggest.topsites", false);
user_pref("browser.search.suggest.enabled", false);
user_pref("browser.shell.checkDefaultBrowser", false);

/* No telemetry, studies or Pocket on a machine this small. */
user_pref("datareporting.healthreport.uploadEnabled", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("toolkit.telemetry.enabled", false);
user_pref("toolkit.telemetry.unified", false);
user_pref("app.shield.optoutstudies.enabled", false);
user_pref("browser.ping-centre.telemetry", false);
user_pref("extensions.pocket.enabled", false);

/* Metrics that match the rest of the desktop. */
user_pref("font.name.monospace.x-western", "DejaVu Sans Mono");
user_pref("font.name.sans-serif.x-western", "DejaVu Sans");
user_pref("font.name.serif.x-western", "DejaVu Serif");
