import Foundation

enum MacroExecutionError: LocalizedError {
    case circularReference, missingReference, tooManySteps, unsupportedAction
    var errorDescription: String? {
        switch self {
        case .circularReference: "组合动作存在循环引用，请修改后重试。"
        case .missingReference: "组合动作中的引用未设置或已删除，请重新选择。"
        case .tooManySteps: "组合动作展开后超过 100 个步骤，请减少步骤或嵌套调用。"
        case .unsupportedAction: "组合动作不支持暂停或恢复映射、切换摇杆模式、唤出常用语，请移除该步骤后重试。"
        }
    }
}

/// The index and the actions it addresses belong to the same immutable snapshot.
struct MacroLibrary {
    private let macros: [ActionMacro]
    private let indices: [UUID: Int]

    init(_ macros: [ActionMacro]) {
        self.macros = macros
        indices = Dictionary(macros.indices.lazy.map { (macros[$0].id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    var hasUniqueIDs: Bool { indices.count == macros.count }

    func contains(_ id: UUID) -> Bool { indices[id] != nil }

    subscript(id: UUID) -> ActionMacro? {
        guard let index = indices[id] else { return nil }
        return macros[index]
    }

    fileprivate func steps(for id: UUID) -> [MacroStep]? {
        guard let index = indices[id] else { return nil }
        return macros[index].steps
    }

    func validate() throws {
        for macro in macros {
            try MacroExecutionPlan.walk(macro, resolve: { self.steps(for: $0) }, visit: { _ in })
        }
    }

    func wouldCreateCycle(referencing childID: UUID, from parentID: UUID) -> Bool {
        if childID == parentID { return true }
        var pending: [UUID] = [], visited: Set<UUID> = []
        func enqueueReferences(_ id: UUID) {
            guard let steps = steps(for: id) else { return }
            for step in steps where step.mapping.action == .macro {
                if let id = step.mapping.macroID { pending.append(id) }
            }
        }
        enqueueReferences(childID)
        while let id = pending.popLast() {
            if id == parentID { return true }
            if visited.insert(id).inserted { enqueueReferences(id) }
        }
        return false
    }
}

/// Expand a snapshot before scheduling so nested calls never restart the runner.
struct MacroExecutionPlan {
    struct Event: Equatable {
        let mapping: ButtonMapping
        let offset: TimeInterval
    }
    let events: [Event]
    let duration: TimeInterval

    init(_ macro: ActionMacro, macros: [ActionMacro]) throws {
        // A stand-alone shortcut never needs to look up another macro.
        lazy var library = MacroLibrary(macros)
        var events: [Event] = [], offset: TimeInterval = 0
        try Self.walk(macro, resolve: { library.steps(for: $0) }) { step in
            if step.mapping.action != .macro {
                events.append(.init(mapping: step.mapping, offset: offset))
            }
            offset += max(0, min(30, step.delay.isFinite ? step.delay : 0))
        }
        self.events = events
        duration = offset
    }

    // Validation and playback count references as steps. Visit a reference
    // after its children so its delay still follows the entire nested call.
    fileprivate static func walk(_ macro: ActionMacro, resolve: (UUID) -> [MacroStep]?,
                                 visit: (MacroStep) -> Void) throws {
        var remainingSteps = 100
        var path: [UUID] = []
        func expand(_ id: UUID, _ steps: [MacroStep]) throws {
            guard !path.contains(id) else { throw MacroExecutionError.circularReference }
            for step in steps {
                guard remainingSteps > 0 else { throw MacroExecutionError.tooManySteps }
                remainingSteps -= 1
                guard step.mapping.action.canRunInMacro else { throw MacroExecutionError.unsupportedAction }
                if step.mapping.action == .macro {
                    guard let child = step.mapping.macroID, let nested = resolve(child) else { throw MacroExecutionError.missingReference }
                    path.append(id)
                    try expand(child, nested)
                    path.removeLast()
                }
                visit(step)
            }
        }
        try expand(macro.id, macro.steps)
    }
}
