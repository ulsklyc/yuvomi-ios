import Foundation
import OpenAPIRuntime
import OpenAPIURLSession
import YuvomiCore

/// Setzt `UpcomingReminders` mit dem generierten Client um.
///
/// Fragt immer nur Aufgaben und Termine ab (`types=task,event`): Andere Herkünfte brächten
/// Gesundheits- und Finanztitel in ein Binary, das laut Apple-Anfrage solche Funktionen nicht hat.
public struct YuvomiUpcomingReminders: UpcomingReminders {
    let client: Client

    /// `from` und `to` als UTC-Zeitpunkt mit Sekunden, etwa `2026-11-03T12:00:00Z`. Seit v2.97.0
    /// beschreibt die Spec beide als String mit Muster statt `format: date-time`, der Generator
    /// kodiert sie also nicht mehr selbst. Gleiche Form wie vorher, damit ältere Server sie lesen.
    static let wireDate = Date.ISO8601FormatStyle()

    public init(server: URL, credential: String, transport: any ClientTransport = URLSessionTransport()) {
        client = Client(serverURL: server, transport: transport, middlewares: [BearerAuth(credential: credential)])
    }

    public func upcoming(from: Date, to: Date) async throws(APIError) -> [UpcomingReminder] {
        let output: Operations.ListUpcomingReminders.Output
        do {
            output = try await client.listUpcomingReminders(query: .init(
                from: from.formatted(Self.wireDate), to: to.formatted(Self.wireDate), types: [.task, .event]
            ))
        } catch {
            throw APIError(classifying: error)
        }
        switch output {
        case .ok(let ok):
            guard case .json(let list) = ok.body else { throw .unexpectedResponse }
            return list.data.compactMap(UpcomingReminder.init)
        case .unauthorized:
            throw .unauthorized
        default:
            throw .unexpectedResponse
        }
    }
}

extension UpcomingReminder {
    /// `nil` für jede Herkunft außer Aufgabe und Termin, auch wenn der Server sie doch schickt.
    ///
    /// Bewusst keine Ausnahme nach der Regel für den unbekannten Wert (ein Eintrag bleibt
    /// sichtbar, nur das Feld wird nicht gedeutet): Die App fragt nur `types=task,event` ab und
    /// hat laut Angabe gegenüber Apple keine Gesundheits- oder Finanzfunktionen. Eine andere
    /// Herkunft kommt nur an, wenn der Server den Filter missachtet, und dann gehört die
    /// Erinnerung nicht aufs Telefon, auch nicht mit allgemeinem Text. Die Antwort selbst
    /// dekodiert trotzdem vollständig, weil `entity_type` ein String ist.
    init?(_ row: Components.Schemas.UpcomingReminder) {
        let origin: ReminderOrigin
        switch row.entityType {
        case "task": origin = .task
        case "event": origin = .event
        default: return nil
        }
        self.init(id: row.id, origin: origin, entityID: row.entityId, title: row.entityTitle ?? "", firesAt: row.firesAt)
    }
}
