import Foundation
import IOKit
import IOKit.ps

/// Reads the battery. An actor, so registry reads stay off the main thread.
actor PowerMonitor {
    private var cachedHealth: (value: BatteryHealth, date: Date)?
    private var healthLookup: Task<BatteryHealth?, Never>?

    func snapshot() throws(PowerMonitorError) -> BatterySnapshot {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { throw .unavailable }
        let sources = list.compactMap {
            IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any]
        }
        return try BatterySnapshot(
            powerSources: sources,
            registry: IORegistry.properties(ofClass: "AppleSmartBattery").first
        )
    }

    /// The "Maximum Capacity" that System Settings shows. No registry key or public API holds it, so this
    /// launches `system_profiler`. Only call it when the figure is about to be displayed.
    /// Yes, a whole process for two digits. They had better be good ones.
    func officialHealth() async -> BatteryHealth? {
        if let cachedHealth, cachedHealth.date.timeIntervalSinceNow > -86_400 { return cachedHealth.value }
        // Shared, and not cancelled with the caller: closing the panel early doesn't waste the launch.
        let lookup = healthLookup ?? Task {
            await SystemProfiler.report("SPPowerDataType").flatMap(BatteryHealth.init(profilerJSON:))
        }
        healthLookup = lookup
        let health = await lookup.value
        healthLookup = nil
        if let health { cachedHealth = (health, .now) }
        return health
    }
}

/// Apple's command line report, for the few figures that no public API has.
nonisolated enum SystemProfiler {
    /// It takes a tenth of a second. After ten, it isn't thinking, it's stuck.
    static func report(_ type: String) async -> Data? {
        await output(of: "/usr/sbin/system_profiler", [type, "-json"], within: .seconds(10))
    }

    /// Everything or nothing: half a report would look like a device without a battery.
    /// Off whatever actor asked, which is usually the main one: launching a process is no job for the menu bar.
    @concurrent static func output(of tool: String, _ arguments: [String], within limit: Duration) async -> Data? {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        return await withTaskGroup(of: Data?.self) { group in
            group.addTask {
                var data = Data()
                do { for try await byte in pipe.fileHandleForReading.bytes { data.append(byte) } } catch { return nil }
                return data
            }
            group.addTask {
                try? await Task.sleep(for: limit)
                return nil
            }
            // Whoever is first stops the other: the report its clock, the clock its report, helpers included.
            defer {
                group.cancelAll()
                process.terminate()
            }
            return await group.next().flatMap(\.self)
        }
    }
}

nonisolated enum IORegistry {
    static func properties(ofClass name: String) -> [[String: Any]] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(name), &iterator) == KERN_SUCCESS
        else { return [] }
        defer { IOObjectRelease(iterator) }

        var result: [[String: Any]] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            var properties: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let dictionary = properties?.takeRetainedValue() as? [String: Any]
            else { continue }
            result.append(dictionary)
        }
        return result
    }
}

/// Wakes only when macOS reports a power source change: level, charger, or time estimate.
@MainActor
final class PowerSourceObserver {
    let changes: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation
    private var source: CFRunLoopSource?

    init() {
        (changes, continuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        let context = Unmanaged.passUnretained(self).toOpaque()
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            // The source is only ever added to the main run loop, so this callback runs on the main thread,
            // and deinit removes the source before `self` goes away.
            MainActor.assumeIsolated {
                _ = Unmanaged<PowerSourceObserver>.fromOpaque(context).takeUnretainedValue().continuation.yield()
            }
        }, context)?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    isolated deinit {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        continuation.finish()
    }
}
