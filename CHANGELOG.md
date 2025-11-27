# Changelog

## [1.1.0] - 2025-11-27

### Changed
- **BREAKING**: Renamed `generateStreamingText()` to `chat()` for better clarity
- **BREAKING**: Renamed `generateText()` to `chatSync()` for consistency
- Improved API documentation with clear usage examples

### Improved
- Simplified method names to match common LLM library conventions
- More intuitive API: `chat()` for streaming, `chatSync()` for complete response

## [1.0.0] - 2025-01-XX

### Added
- Initial production release
- Support for iOS (12.0+) and Android (API 24+)
- Multiple LLM instance management
- Real-time streaming via EventChannel
- Self-contained plugin with bundled MNN dependencies
- Example app demonstrating chat interface
- Comprehensive documentation (README, API reference)

### Supported Platforms
- **Android**: arm64-v8a, armeabi-v7a
- **iOS**: arm64 (Metal GPU acceleration)

### Dependencies
- MNN framework 3.3.0
- Flutter SDK 3.0.0+
- Android NDK 26+

### Notes
- Based on MNN LLM engine from Alibaba MNN project
- Includes video/multimodal processing capabilities (for future expansion)
- Optimized for commercial deployment

