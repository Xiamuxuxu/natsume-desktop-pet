import Carbon

@MainActor
final class CornerShortcut {
    private static let signature: OSType = 0x4E415453 // NATS
    private let move: () -> Void
    private var handler: EventHandlerRef?
    private var hotKey: EventHotKeyRef?
    private var lastPress: EventTime?

    private func handle(_ event: EventRef) {
        if GetEventKind(event) == UInt32(kEventHotKeyReleased) {
            lastPress = nil
            return
        }

        // Ignore auto-repeat, but recover if a key-up was lost during a desktop switch.
        let now = GetEventTime(event)
        defer { lastPress = now }
        if let lastPress, now - lastPress < 1 { return }
        move()
    }

    init?(move: @escaping () -> Void) {
        self.move = move
        // Receive the global hot key before AppKit routes events to a window or menu.
        let target = GetEventDispatcherTarget()
        let eventTypes = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let installed = InstallEventHandler(target, { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let status = GetEventParameter(event, OSType(kEventParamDirectObject), OSType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &key)
            return MainActor.assumeIsolated {
                guard status == noErr, key.signature == CornerShortcut.signature, key.id == 1 else {
                    return OSStatus(eventNotHandledErr)
                }
                Unmanaged<CornerShortcut>.fromOpaque(context).takeUnretainedValue().handle(event)
                return noErr
            }
        }, eventTypes.count, eventTypes, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard installed == noErr else { return nil }
        let key = EventHotKeyID(signature: Self.signature, id: 1)
        let registered = RegisterEventHotKey(UInt32(kVK_ANSI_M), UInt32(controlKey | shiftKey),
                                             key, target, OptionBits(kEventHotKeyExclusive), &hotKey)
        if registered != noErr {
            if let handler { RemoveEventHandler(handler) }
            handler = nil
            return nil
        }
    }

    isolated deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }
}
