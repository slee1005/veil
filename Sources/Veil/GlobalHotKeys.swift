import Carbon

@MainActor
final class GlobalHotKeys {
    enum Action: UInt32, CaseIterable {
        case visibility = 1, lock, newMask, controls
        var keyCode: UInt32 {
            switch self {
            case .visibility: return UInt32(kVK_ANSI_H)
            case .lock: return UInt32(kVK_ANSI_L)
            case .newMask: return UInt32(kVK_ANSI_N)
            case .controls: return UInt32(kVK_ANSI_P)
            }
        }
    }

    private var references: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private let callback: (Action) -> Void

    init(callback: @escaping (Action) -> Void) { self.callback = callback }

    func register() -> Bool {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                          EventParamType(typeEventHotKeyID), nil,
                                          MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            guard result == noErr, identifier.signature == 0x5645494C else {
                return OSStatus(eventNotHandledErr)
            }
            let manager = Unmanaged<GlobalHotKeys>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated {
                if let action = Action(rawValue: identifier.id) { manager.callback(action) }
            }
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { return false }

        var allRegistered = true
        for action in Action.allCases {
            var reference: EventHotKeyRef?
            let identifier = EventHotKeyID(signature: 0x5645494C, id: action.rawValue)
            let result = RegisterEventHotKey(action.keyCode, UInt32(controlKey | optionKey | cmdKey),
                                            identifier, GetApplicationEventTarget(), 0, &reference)
            if result == noErr, let reference { references.append(reference) }
            else { allRegistered = false }
        }
        return allRegistered
    }

    func unregister() {
        references.forEach { UnregisterEventHotKey($0) }
        references.removeAll()
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }
}
