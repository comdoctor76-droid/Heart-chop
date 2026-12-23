import AppKit

// 글꼴에 없는 글자를 그린 뒤에도 다음 글자가 제자리에 찍히는지 확인한다.
let width = 1440, height = 900
let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
MacCanvas().render(in: context, size: CGSize(width: width, height: height)) { c in
    c.rect(0, 0, c.width, c.height, Ink(0x000000))
    c.text("가━✓", 600, 400, 30, Ink(0xFFFFFF))     // Menlo 에 없는 글자
    c.text("MMMM", 20, 860, 30, Ink(0xFFFFFF))      // 이어서 그리는 보통 글자
}

/// 위에서부터 센 좌표의 영역에 찍힌 점의 수
func lit(_ x: Range<Int>, _ y: Range<Int>) -> Int {
    let data = context.data!.assumingMemoryBound(to: UInt8.self)
    return y.reduce(0) { sum, row in sum + x.filter { data[(row * width + $0) * 4] > 128 }.count }
}

let found = lit(20..<100, 830..<870)
guard found > 50 else { print("실패: 좌하단 글자가 밀렸습니다 (\(found))"); exit(1) }
print("OK 글자 위치 (\(found))")
