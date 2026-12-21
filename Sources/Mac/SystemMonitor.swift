import Darwin
import Foundation

/// 이 맥의 실제 CPU, 메모리, 네트워크 상태를 읽는다.
final class SystemMonitor {
    private let host = mach_host_self()
    private var lastTicks: [(busy: UInt32, total: UInt32)] = []
    private var lastTraffic: [String: (received: UInt32, sent: UInt32)] = [:]
    private var lastTrafficTime: TimeInterval?

    func sample() -> SystemSample {
        var s = SystemSample()
        s.cores = cores()
        s.memoryTotal = Double(ProcessInfo.processInfo.physicalMemory)
        s.memoryUsed = memoryUsed()
        s.swapUsed = swapUsed()
        s.load = load()
        if let (received, sent) = traffic() {
            s.netIn = received
            s.netOut = sent
        }
        s.uptime = uptime()
        return s
    }

    /// 직전 측정 이후의 코어별 사용률. 첫 측정은 비교 대상이 없어 nil.
    private func cores() -> [Double]? {
        var count: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &count, &info, &infoCount) == KERN_SUCCESS,
              let ticks = info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: ticks)),
                          vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
        }

        let now: [(busy: UInt32, total: UInt32)] = (0..<Int(count)).map { core in
            func tick(_ state: Int32) -> UInt32 {
                UInt32(bitPattern: ticks[core * Int(CPU_STATE_MAX) + Int(state)])
            }
            let busy = tick(CPU_STATE_USER) &+ tick(CPU_STATE_SYSTEM) &+ tick(CPU_STATE_NICE)
            return (busy, busy &+ tick(CPU_STATE_IDLE))
        }
        defer { lastTicks = now }
        guard lastTicks.count == now.count else { return nil }
        return zip(now, lastTicks).map { new, old in
            let total = new.total &- old.total
            return total == 0 ? 0 : Double(new.busy &- old.busy) / Double(total)
        }
    }

    /// 활성 상태 보기의 "사용된 메모리"와 같은 방식: 앱 + 와이어드 + 압축.
    private func memoryUsed() -> Double? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        var pageSize: vm_size_t = 0
        guard result == KERN_SUCCESS, host_page_size(host, &pageSize) == KERN_SUCCESS else { return nil }
        let pages = Double(stats.internal_page_count) - Double(stats.purgeable_count)
            + Double(stats.wire_count) + Double(stats.compressor_page_count)
        return max(pages, 0) * Double(pageSize)
    }

    private func swapUsed() -> Double? {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return nil }
        return Double(usage.xsu_used)
    }

    private func load() -> [Double]? {
        var values = [Double](repeating: 0, count: 3)
        return getloadavg(&values, 3) == 3 ? values : nil
    }

    private func uptime() -> Double? {
        var boot = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0, boot.tv_sec > 0 else { return nil }
        return Date().timeIntervalSince1970 - Double(boot.tv_sec)
    }

    /// Wi-Fi 와 이더넷(en*)의 초당 송수신량.
    private func traffic() -> (Double, Double)? {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return nil }
        defer { freeifaddrs(first) }

        var now: [String: (received: UInt32, sent: UInt32)] = [:]
        var next = first
        while let item = next {
            next = item.pointee.ifa_next
            let name = String(cString: item.pointee.ifa_name)
            guard name.hasPrefix("en"),
                  let address = item.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK),
                  let data = item.pointee.ifa_data?.assumingMemoryBound(to: if_data.self) else { continue }
            now[name] = (data.pointee.ifi_ibytes, data.pointee.ifi_obytes)
        }

        let time = ProcessInfo.processInfo.systemUptime
        defer {
            lastTraffic = now
            lastTrafficTime = time
        }
        guard let before = lastTrafficTime, time > before else { return nil }
        var received = 0.0, sent = 0.0
        for (name, new) in now {
            // 새로 나타난 장치는 다음 측정부터 센다. 32비트 카운터는 넘쳐도 &- 로 바르게 계산된다.
            guard let old = lastTraffic[name] else { continue }
            received += Double(new.received &- old.received)
            sent += Double(new.sent &- old.sent)
        }
        return (received / (time - before), sent / (time - before))
    }
}
