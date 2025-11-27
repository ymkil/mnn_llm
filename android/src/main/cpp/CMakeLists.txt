cmake_minimum_required(VERSION 3.18.0)

project("mnn_llm_native")

# Paths
set(LLM_CORE_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/llm_core")
set(MNN_DEPS_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/mnn_deps")

# Prebuilt libMNN location (src/main/jniLibs/{abi}/libMNN.so)
set(MNN_LIB_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../jniLibs/${CMAKE_ANDROID_ARCH_ABI}")

# Include directories (only headers needed at compile time)
include_directories(
    "${MNN_DEPS_ROOT}/include"                        # MNN public headers
    "${MNN_DEPS_ROOT}/llm/include"                    # LLM API headers
    "${MNN_DEPS_ROOT}/tools/cv/include"               # CV helpers
    "${MNN_DEPS_ROOT}/3rd_party/flatbuffers/include"  # Flatbuffers
    "${MNN_DEPS_ROOT}/3rd_party"                      # RapidJSON (3rd_party/rapidjson/…)
    "${MNN_DEPS_ROOT}/3rd_party/half"                 # Half precision
    "${MNN_DEPS_ROOT}/3rd_party/imageHelper"          # stb image helpers
    "${LLM_CORE_ROOT}"                            # LLM session + processor
    "${LLM_CORE_ROOT}/third_party"                # nlohmann/json.hpp
)

# Source files
file(GLOB LLM_CORE_SRCS
    "${LLM_CORE_ROOT}/*.cpp"
)
file(GLOB VIDEO_SRCS
    "${LLM_CORE_ROOT}/video/*.cpp"
)

add_library(mnn_llm_native SHARED
            mnn_llm_native.cpp
            ${LLM_CORE_SRCS}
            ${VIDEO_SRCS}
)

# Import required shared libraries from jniLibs
add_library(MNN SHARED IMPORTED)
set_target_properties(MNN PROPERTIES IMPORTED_LOCATION "${MNN_LIB_DIR}/libMNN.so")
add_library(MNN_Express SHARED IMPORTED)
set_target_properties(MNN_Express PROPERTIES IMPORTED_LOCATION "${MNN_LIB_DIR}/libMNN_Express.so")
add_library(llm SHARED IMPORTED)
set_target_properties(llm PROPERTIES IMPORTED_LOCATION "${MNN_LIB_DIR}/libllm.so")

target_link_libraries(mnn_llm_native
                      MNN
                      MNN_Express
                      llm
                      android
                      log
                      mediandk)

target_compile_definitions(mnn_llm_native PRIVATE 
    LLM_USE_MINJA
    CPPHTTPLIB_NO_EXCEPTIONS
)

target_link_options(mnn_llm_native PRIVATE "-Wl,-z,max-page-size=16384")
