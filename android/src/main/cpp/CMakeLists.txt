cmake_minimum_required(VERSION 3.22.1)

project("mnn_llm_plugin")

# Must match the library name in System.loadLibrary()

# Source files
add_library(${CMAKE_PROJECT_NAME} SHARED
    # JNI interface (complete from demo, only package name changed)
    mnn_llm_jni.cpp
    
    # Core implementations
    llm_core/llm_session.cpp
    llm_core/crash_util.cpp
    llm_core/processor.cpp
    
    # Video processing
    llm_core/video/video_decoder.cpp
    llm_core/video/byte_buffer_decoder.cpp
    llm_core/video/image_utils.cpp
    llm_core/video/video_processor.cpp
)

# Add 16KB page size support (required for Android 15+ devices)
target_link_options(${CMAKE_PROJECT_NAME} PRIVATE "-Wl,-z,max-page-size=16384")

# Paths
set(LLM_CORE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/llm_core")
set(MNN_DEPS_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/mnn_deps")

# Prebuilt libMNN location (src/main/jniLibs/{abi}/)
set(MNN_LIB_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../jniLibs/${CMAKE_ANDROID_ARCH_ABI}")

# Include directories
include_directories(
    "${MNN_DEPS_ROOT}/include"                        # MNN public headers
    "${MNN_DEPS_ROOT}/llm/include"                    # LLM API headers
    "${MNN_DEPS_ROOT}/tools/cv/include"               # CV helpers
    "${MNN_DEPS_ROOT}/3rd_party/flatbuffers/include"  # Flatbuffers
    "${MNN_DEPS_ROOT}/3rd_party"                      # RapidJSON, half, etc.
    "${MNN_DEPS_ROOT}/3rd_party/half"                 # Half precision
    "${MNN_DEPS_ROOT}/3rd_party/imageHelper"          # stb image helpers
    "${LLM_CORE_ROOT}"                                # LLM session + processor
    "${LLM_CORE_ROOT}/third_party"                    # nlohmann/json.hpp
)

# Import prebuilt MNN library from jniLibs
# Android will use single libMNN.so with all features built-in
add_library(MNN SHARED IMPORTED)
set_target_properties(MNN PROPERTIES IMPORTED_LOCATION "${MNN_LIB_DIR}/libMNN.so")

# Link libraries
target_link_libraries(${CMAKE_PROJECT_NAME}
    MNN
    android
    log
    mediandk  # MediaCodec for video decoding
)

# Compiler definitions
target_compile_definitions(${CMAKE_PROJECT_NAME} PRIVATE 
    LLM_USE_MINJA
    CPPHTTPLIB_NO_EXCEPTIONS
)
