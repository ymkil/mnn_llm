#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint mnn_llm.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'mnn_llm'
  s.version          = '0.0.1'
  s.summary          = 'MNN LLM Flutter Plugin'
  s.description      = <<-DESC
MNN LLM Flutter Plugin
                       DESC
  s.homepage         = 'http://example.com'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Your Company' => 'email@example.com' }
  s.source           = { :path => '.' }
  
  # Sources: Plugin Classes only (no need to compile engine sources on iOS, using vendored framework)
  s.source_files = 'Classes/**/*'
  
  s.public_header_files = 'Classes/**/*.h'
  
  s.dependency 'Flutter'
  s.vendored_frameworks = 'Frameworks/MNN.framework'

  # iOS uses MNN.framework which includes all headers and implementations
  # Only need to configure framework search path and language standard
  s.pod_target_xcconfig = {
    'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
    'FRAMEWORK_SEARCH_PATHS' => '"$(PODS_TARGET_SRCROOT)/Frameworks"',
    'OTHER_LDFLAGS' => '-framework MNN'
  }
end
