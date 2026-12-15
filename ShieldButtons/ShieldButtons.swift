import ManagedSettings

final class ShieldButtons: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(respond(to: action))
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(respond(to: action))
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken, completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(respond(to: action))
    }

    private func respond(to action: ShieldAction) -> ShieldActionResponse {
        let store = Store.shared
        store.sync()
        guard store.phase() == .gate else { return .close }
        switch action {
        case .primaryButtonPressed:
            store.addWin()
            store.nextScreen = .win
        case .secondaryButtonPressed:
            store.nextScreen = .still
        default:
            return .close
        }
        return .openParentalControlsApp
    }
}
