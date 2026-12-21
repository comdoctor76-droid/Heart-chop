// swift-tools-version:5.5
// 화면과 무관한 핵심 로직만 테스트하기 위한 패키지입니다.
// 실제 화면보호기 빌드는 install.sh 가 담당합니다.
import PackageDescription

let package = Package(
    name: "AutoCoder",
    targets: [
        .target(name: "AutoCoderCore"),
        .testTarget(name: "AutoCoderCoreTests", dependencies: ["AutoCoderCore"]),
    ]
)
