import Foundation
import CoreBluetooth
import YCProductSDK

final class HistoryReadSafety {
    static let sleep = HistoryReadSafety()
    static let health = HistoryReadSafety()

    struct Read {
        let id = UUID()
        let peripheral: CBPeripheral?
    }

    struct Deletion {
        let read: Read
        let types: [YCDeleteHealthDataType]
    }

    private let lock = NSRecursiveLock()
    private var readers = Set<UUID>()
    private var eligible: UUID?
    private var receipt: Deletion?
    private var deleting: UUID?

    static func invalidateAll() {
        for category in [sleep, health] {
            category.lock.withLock {
                category.eligible = nil
                category.receipt = nil
            }
        }
    }

    func beginRead() -> Read? {
        lock.withLock {
            eligible = nil
            receipt = nil
            guard deleting == nil else { return nil }
            let read = Read(peripheral: YCProduct.shared.currentPeripheral)
            if readers.isEmpty, read.peripheral?.state == .connected { eligible = read.id }
            readers.insert(read.id)
            return read
        }
    }

    @discardableResult
    func finishRead(_ read: Read, types: [YCDeleteHealthDataType] = []) -> String? {
        lock.withLock {
            guard readers.remove(read.id) != nil, eligible == read.id,
                  !types.isEmpty, isLive(read) else { return nil }
            receipt = Deletion(read: read, types: types)
            return read.id.uuidString
        }
    }

    private func isLive(_ read: Read) -> Bool {
        guard let peer = read.peripheral else { return false }
        return peer === YCProduct.shared.currentPeripheral && peer.state == .connected
    }

    func takeReceipt(_ token: String?) -> Deletion? {
        lock.withLock {
            guard let grant = receipt, grant.read.id.uuidString == token else { return nil }
            receipt = nil
            guard eligible == grant.read.id, isLive(grant.read) else { return nil }
            deleting = grant.read.id
            return grant
        }
    }

    func dispatchDelete(_ grant: Deletion, action: (CBPeripheral) -> Void) -> Bool {
        lock.withLock {
            guard deleting == grant.read.id, eligible == grant.read.id, isLive(grant.read),
                  let peer = grant.read.peripheral else { return false }
            action(peer)
            return true
        }
    }

    func finishDelete(_ grant: Deletion) -> Bool {
        lock.withLock {
            guard deleting == grant.read.id else { return false }
            deleting = nil
            let valid = eligible == grant.read.id && isLive(grant.read)
            eligible = nil
            return valid
        }
    }
}
