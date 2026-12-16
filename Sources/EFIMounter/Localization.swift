import Foundation

// MARK: - Languages

/// Languages the user can pick in the app. `.system` follows the macOS preferred language.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, en, it, es, fr, de, pt

    static let defaultsKey = "appLanguage"

    var id: String { rawValue }

    /// Name shown in the language picker (each language in its own name).
    var displayName: String {
        switch self {
        case .system: return tr(.systemLanguage)
        case .en: return "English"
        case .it: return "Italiano"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        case .pt: return "Português"
        }
    }

    /// The concrete language in use: the user's choice, or the best match for the system.
    static var resolved: AppLanguage {
        let stored = UserDefaults.standard.string(forKey: defaultsKey).flatMap(AppLanguage.init(rawValue:)) ?? .system
        if stored != .system { return stored }
        for identifier in Locale.preferredLanguages {
            let code = String(identifier.prefix(2))
            if let match = AppLanguage(rawValue: code), match != .system { return match }
        }
        return .en
    }
}

// MARK: - Strings

enum L10nKey {
    case partitionsTitle, refresh, searching, noneFound
    case openAfterMount, launchAtLogin, launchAtLoginError
    case unmountAll, quit, language, systemLanguage
    case boot, bootHelp, openInFinder, mount, unmount
    case copyIdentifier, forceUnmount, notMounted
    case invalidIdentifier, commandFailed, cancelled
    case readTimeout, diskChanged, invalidList
    case mountPrompt, unmountPrompt
}

/// Returns the string for `key` in the current language, falling back to English.
/// Placeholders follow `String(format:)` (`%@` for strings, `%d` for integers).
func tr(_ key: L10nKey, _ args: CVarArg...) -> String {
    let language = AppLanguage.resolved
    let table = translations[key] ?? [:]
    let format = table[language] ?? table[.en] ?? "\(key)"
    return args.isEmpty ? format : String(format: format, arguments: args)
}

/// To add a language: add a case to `AppLanguage` and one entry per key below.
private let translations: [L10nKey: [AppLanguage: String]] = [
    .partitionsTitle: [
        .en: "EFI Partitions", .it: "Partizioni EFI", .es: "Particiones EFI",
        .fr: "Partitions EFI", .de: "EFI-Partitionen", .pt: "Partições EFI",
    ],
    .refresh: [
        .en: "Refresh", .it: "Aggiorna", .es: "Actualizar",
        .fr: "Actualiser", .de: "Aktualisieren", .pt: "Atualizar",
    ],
    .searching: [
        .en: "Searching…", .it: "Ricerca in corso…", .es: "Buscando…",
        .fr: "Recherche…", .de: "Suche…", .pt: "A procurar…",
    ],
    .noneFound: [
        .en: "No EFI partitions found.", .it: "Nessuna partizione EFI trovata.",
        .es: "No se encontraron particiones EFI.", .fr: "Aucune partition EFI trouvée.",
        .de: "Keine EFI-Partitionen gefunden.", .pt: "Nenhuma partição EFI encontrada.",
    ],
    .openAfterMount: [
        .en: "Open in Finder after mounting", .it: "Apri nel Finder dopo il mount",
        .es: "Abrir en Finder tras montar", .fr: "Ouvrir dans le Finder après montage",
        .de: "Nach dem Mounten im Finder öffnen", .pt: "Abrir no Finder após montar",
    ],
    .launchAtLogin: [
        .en: "Launch at login", .it: "Avvia al login", .es: "Abrir al iniciar sesión",
        .fr: "Lancer à l’ouverture de session", .de: "Bei der Anmeldung starten", .pt: "Abrir ao iniciar sessão",
    ],
    .launchAtLoginError: [
        .en: "Launch at login: %@", .it: "Avvio al login: %@", .es: "Abrir al iniciar sesión: %@",
        .fr: "Lancement à l’ouverture de session : %@", .de: "Start bei Anmeldung: %@", .pt: "Abrir ao iniciar sessão: %@",
    ],
    .unmountAll: [
        .en: "Unmount all", .it: "Smonta tutte", .es: "Desmontar todas",
        .fr: "Tout démonter", .de: "Alle auswerfen", .pt: "Desmontar todas",
    ],
    .quit: [
        .en: "Quit", .it: "Esci", .es: "Salir", .fr: "Quitter", .de: "Beenden", .pt: "Sair",
    ],
    .language: [
        .en: "Language", .it: "Lingua", .es: "Idioma", .fr: "Langue", .de: "Sprache", .pt: "Idioma",
    ],
    .systemLanguage: [
        .en: "System", .it: "Sistema", .es: "Sistema", .fr: "Système", .de: "System", .pt: "Sistema",
    ],
    .boot: [
        .en: "BOOT", .it: "AVVIO", .es: "ARRANQUE", .fr: "DÉMARRAGE", .de: "BOOT", .pt: "ARRANQUE",
    ],
    .bootHelp: [
        .en: "OpenCore booted the system from this EFI",
        .it: "OpenCore ha avviato il sistema da questa EFI",
        .es: "OpenCore arrancó el sistema desde esta EFI",
        .fr: "OpenCore a démarré le système depuis cette EFI",
        .de: "OpenCore hat das System von dieser EFI gestartet",
        .pt: "O OpenCore arrancou o sistema a partir desta EFI",
    ],
    .openInFinder: [
        .en: "Open in Finder", .it: "Apri nel Finder", .es: "Abrir en Finder",
        .fr: "Ouvrir dans le Finder", .de: "Im Finder öffnen", .pt: "Abrir no Finder",
    ],
    .mount: [
        .en: "Mount", .it: "Monta", .es: "Montar", .fr: "Monter", .de: "Mounten", .pt: "Montar",
    ],
    .unmount: [
        .en: "Unmount", .it: "Smonta", .es: "Desmontar", .fr: "Démonter", .de: "Auswerfen", .pt: "Desmontar",
    ],
    .copyIdentifier: [
        .en: "Copy identifier (%@)", .it: "Copia identificatore (%@)", .es: "Copiar identificador (%@)",
        .fr: "Copier l’identifiant (%@)", .de: "Kennung kopieren (%@)", .pt: "Copiar identificador (%@)",
    ],
    .forceUnmount: [
        .en: "Force unmount", .it: "Smonta forzatamente", .es: "Forzar desmontaje",
        .fr: "Forcer le démontage", .de: "Auswerfen erzwingen", .pt: "Forçar desmontagem",
    ],
    .notMounted: [
        .en: "not mounted", .it: "non montata", .es: "no montada",
        .fr: "non montée", .de: "nicht gemountet", .pt: "não montada",
    ],
    .invalidIdentifier: [
        .en: "Invalid identifier: %@", .it: "Identificatore non valido: %@", .es: "Identificador no válido: %@",
        .fr: "Identifiant non valide : %@", .de: "Ungültige Kennung: %@", .pt: "Identificador inválido: %@",
    ],
    .commandFailed: [
        .en: "Command failed (exit code %d).", .it: "Comando fallito (codice %d).",
        .es: "El comando falló (código %d).", .fr: "La commande a échoué (code %d).",
        .de: "Befehl fehlgeschlagen (Code %d).", .pt: "O comando falhou (código %d).",
    ],
    .cancelled: [
        .en: "Operation cancelled.", .it: "Operazione annullata.", .es: "Operación cancelada.",
        .fr: "Opération annulée.", .de: "Vorgang abgebrochen.", .pt: "Operação cancelada.",
    ],
    .readTimeout: [
        .en: "Read timed out (%@).", .it: "Tempo di lettura scaduto (%@).", .es: "Tiempo de lectura agotado (%@).",
        .fr: "Délai de lecture dépassé (%@).", .de: "Zeitüberschreitung beim Lesen (%@).", .pt: "Tempo de leitura esgotado (%@).",
    ],
    .diskChanged: [
        .en: "Cannot verify EFI %@. Refresh the list.", .it: "Impossibile verificare la EFI %@. Aggiorna l’elenco.",
        .es: "No se puede verificar la EFI %@. Actualiza la lista.", .fr: "EFI %@ non vérifiable. Actualisez la liste.",
        .de: "EFI %@ nicht überprüfbar. Liste aktualisieren.", .pt: "Não foi possível verificar a EFI %@. Atualize a lista.",
    ],
    .invalidList: [
        .en: "Invalid disk list.", .it: "Elenco dischi non valido.", .es: "Lista de discos no válida.",
        .fr: "Liste de disques invalide.", .de: "Ungültige Festplattenliste.", .pt: "Lista de discos inválida.",
    ],
    .mountPrompt: [
        .en: "EFI Mounter wants to mount the EFI partition %@.",
        .it: "EFI Mounter vuole montare la partizione EFI %@.",
        .es: "EFI Mounter quiere montar la partición EFI %@.",
        .fr: "EFI Mounter souhaite monter la partition EFI %@.",
        .de: "EFI Mounter möchte die EFI-Partition %@ mounten.",
        .pt: "O EFI Mounter quer montar a partição EFI %@.",
    ],
    .unmountPrompt: [
        .en: "EFI Mounter wants to unmount the EFI partition %@.",
        .it: "EFI Mounter vuole smontare la partizione EFI %@.",
        .es: "EFI Mounter quiere desmontar la partición EFI %@.",
        .fr: "EFI Mounter souhaite démonter la partition EFI %@.",
        .de: "EFI Mounter möchte die EFI-Partition %@ auswerfen.",
        .pt: "O EFI Mounter quer desmontar a partição EFI %@.",
    ],
]
