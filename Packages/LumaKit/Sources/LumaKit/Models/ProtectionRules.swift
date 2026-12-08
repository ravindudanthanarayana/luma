import Foundation

/// Built-in never-close rules: bundle-ID prefixes and keywords for tools that must keep running.
public struct ProtectionRules: Sendable, Hashable {
    public struct Rule: Sendable, Hashable {
        public let reason: ProtectionReason
        /// Matched against the start of the bundle identifier (case-insensitive).
        public let bundleIDPrefixes: [String]
        /// Matched anywhere in the bundle identifier or app name (case-insensitive).
        public let keywords: [String]

        public init(reason: ProtectionReason, bundleIDPrefixes: [String] = [], keywords: [String] = []) {
            self.reason = reason
            self.bundleIDPrefixes = bundleIDPrefixes.map { $0.lowercased() }
            self.keywords = keywords.map { $0.lowercased() }
        }

        func matches(_ app: ApplicationInfo) -> Bool {
            let id = app.bundleID?.lowercased() ?? ""
            if !id.isEmpty, bundleIDPrefixes.contains(where: { id == $0 || id.hasPrefix($0 + ".") }) {
                return true
            }
            let name = app.name.lowercased()
            return keywords.contains { id.contains($0) || name.contains($0) }
        }
    }

    public var rules: [Rule]
    /// Executables in these folders belong to macOS.
    public var systemPathPrefixes: [String]
    /// Anything running inside one of these processes is protected (terminal sessions, shells, editors).
    public var shellProcessNames: Set<String>

    public init(rules: [Rule], systemPathPrefixes: [String], shellProcessNames: Set<String>) {
        self.rules = rules
        self.systemPathPrefixes = systemPathPrefixes
        self.shellProcessNames = shellProcessNames
    }

    public func reasons(for app: ApplicationInfo) -> [ProtectionReason] {
        var found: [ProtectionReason] = []
        if let id = app.bundleID?.lowercased(), id.hasPrefix("com.apple.") || id == "com.apple" {
            found.append(.macOS)
        } else if isSystemPath(app.executablePath) || isSystemPath(app.bundlePath) {
            found.append(.macOS)
        }
        for rule in rules where rule.matches(app) && !found.contains(rule.reason) {
            found.append(rule.reason)
        }
        return found
    }

    public func isSystemPath(_ path: String?) -> Bool {
        guard let path else { return false }
        return systemPathPrefixes.contains { path.hasPrefix($0) }
    }

    public static let `default` = ProtectionRules(
        rules: [
            Rule(reason: .developerTool,
                 bundleIDPrefixes: [
                    "com.googlecode.iterm2", "dev.warp", "net.kovidgoyal.kitty", "org.alacritty", "io.alacritty",
                    "com.mitchellh.ghostty", "co.zeit.hyper", "com.github.wez.wezterm", "com.microsoft.vscode",
                    "com.microsoft.VSCodeInsiders", "com.vscodium", "com.todesktop.230313mzl4w4u92", "dev.zed",
                    "com.sublimetext", "com.panic.nova", "com.jetbrains", "com.google.android.studio",
                    "com.docker", "dev.orbstack", "com.github.githubclient", "com.fournova.tower",
                    "com.DanPristupov.Fork", "com.postmanlabs.mac", "com.sequel-ace", "com.tinyapp.tableplus",
                    "com.anthropic", "com.openai.codex", "com.exafunction.windsurf", "com.google.antigravity",
                    "io.lima-vm", "com.utmapp", "com.parallels", "com.vmware",
                 ],
                 keywords: ["terminal", "iterm", "xcode", "simulator", "ollama", "lima", "colima"]),
            Rule(reason: .security,
                 bundleIDPrefixes: [
                    "com.1password", "com.agilebits", "com.bitwarden", "com.lastpass", "com.dashlane",
                    "at.obdev.littlesnitch", "com.objective-see", "com.malwarebytes", "com.crowdstrike",
                    "com.sentinelone", "com.sophos", "com.eset", "com.kaspersky", "com.avast", "com.avg",
                    "com.norton", "com.symantec", "com.bitdefender", "com.microsoft.wdav", "com.jamf",
                    "io.kandji", "com.mosyle", "com.tailscale", "io.tailscale", "com.wireguard", "com.nordvpn",
                    "com.expressvpn", "com.privateinternetaccess", "com.cisco.anyconnect", "com.cisco.secureclient",
                    "com.paloaltonetworks", "com.yubico", "com.okta", "com.duosecurity", "com.zscaler",
                    "org.keepassxc", "com.cloudflare.1dot1dot1dot1",
                 ],
                 keywords: ["antivirus", "firewall", "vpn", "password", "keychain", "endpoint", "defender"]),
            Rule(reason: .hardware,
                 bundleIDPrefixes: [
                    "com.rogueamoeba", "org.pqrs.karabiner", "com.hegenberg.bettertouchtool", "com.logi",
                    "com.logitech", "com.steelseries", "com.corsair", "com.elgato", "com.focusrite",
                    "com.universal-audio", "com.displaylink", "pro.betterdisplay", "fyi.lunar",
                    "me.guillaumeb.monitorcontrol", "com.bjango.istatmenus", "com.razer", "com.wacom",
                    "com.plugable", "com.existential.audio", "com.blackhole", "com.nvidia", "com.amd",
                    "com.knollsoft.rectangle", "com.crowdcafe.windowmagnet", "com.lwouis.alt-tab-macos",
                    "net.tunabellysoftware.tgpro", "com.apphousekitchen.aldente", "com.jordanbaird.ice",
                    "com.surteesstudios.bartender", "com.stairways.keyboardmaestro", "com.raycast",
                    "com.runningwithcrayons.alfred",
                 ],
                 keywords: ["audio", "sound", "driver", "bluetooth", "display", "keyboard", "mouse", "trackpad",
                            "tablet", "printer", "scanner", "battery", "input method", "inputmethod"]),
            Rule(reason: .productivity,
                 bundleIDPrefixes: ["net.domzilla.caffeine", "com.lightheadsw.caffeine", "com.if.amphetamine",
                                    "com.backblaze", "com.carbonite", "com.crashplan", "com.arqbackup"],
                 keywords: ["backup", "caffeine", "amphetamine", "time machine"]),
        ],
        systemPathPrefixes: [
            "/System/", "/usr/", "/bin/", "/sbin/", "/Library/Apple/", "/private/var/db/",
            "/Library/Developer/", "/Applications/Xcode",
        ],
        shellProcessNames: [
            "zsh", "bash", "sh", "fish", "dash", "ksh", "tcsh", "csh", "nu", "xonsh", "pwsh",
            "tmux", "screen", "ssh", "sshd", "login", "mosh-server",
        ]
    )
}
