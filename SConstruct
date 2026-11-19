#!python
import os
import subprocess
import sys
from shutil import copyfile

opts = Variables([], ARGUMENTS)

# Gets the standard flags CC, CCX, etc.
try:
    env = DefaultEnvironment(tools=['default', 'compilation_db'])
except:
    print("Compilation Database creation is not supported. Please consider upgrading to SCons 4.x.x!")
    env = DefaultEnvironment()

# Make sure the SCons env PATH carries the emsdk toolchain (emcc/em++/emar),
# exactly as godot-cpp's SConstruct does: without this, the web branch's
# by-name compiler resolution fails when the host PATH does not already
# contain the emscripten bin dir (e.g. inside the container build stages).
env.PrependENVPath("PATH", os.getenv("PATH"))

# Local dependency paths, adapt them to your setup
godot_headers_path = "godot-cpp/gdextension/"
cpp_bindings_path = "godot-cpp/"
cpp_library = "libgodot-cpp"

rte_cpp_path = "src/raster-tile-extractor/"
rte_libpath = "src/raster-tile-extractor/build/"
rte_library = "libRasterTileExtractor"

# Web static GDAL dependency libs pulled in explicitly by the final wasm-ld
# (set in the web branch; see the gdal_deps_libs assignment there).
gdal_deps_libs = []

vector_cpp_path = "src/vector-extractor/"
vector_libpath = "src/vector-extractor/build/"
vector_library = "libVectorExtractor"

demo_path = "demo/addons/geodot/"

# Try to detect the host platform automatically.
# This is used if no `platform` argument is passed
if sys.platform.startswith('linux'):
    host_platform = 'linux'
elif sys.platform == 'darwin':
    host_platform = 'macos'
elif sys.platform == 'win32' or sys.platform == 'msys':
    host_platform = 'windows'
else:
    host_platform = "Unknown platform: " + sys.platform

# Define our options
opts.Add(EnumVariable('target', "Compilation target",
         'debug', ['d', 'debug', 'r', 'release']))
opts.Add(EnumVariable('platform', 'Compilation platform', host_platform,
                      allowed_values=('linux', 'macos', 'windows', 'web'), ignorecase=2))
opts.Add(EnumVariable('arch', 'Compilation architecture (for Apple Silicon)', 'x86_64', ['x86_64', 'arm64']))
opts.Add(BoolVariable('use_llvm', "Use the LLVM / Clang compiler", 'no'))
opts.Add(EnumVariable('precision', "Float precision: single (32bit) or double (64bit)", '', allowed_values=('single', 'double')), default='single')
opts.Add(BoolVariable('compiledb',
          "Build a Compilation Database, e.g. for live error reporting in VSCodium", 'no'))
opts.Add(BoolVariable('threads',
          "Enable threading support (Web only, ignored elsewhere)", 'no'))
opts.Add(PathVariable('target_path',
         'The path where the lib is installed.', demo_path))
opts.Add(PathVariable('target_name', 'The library name.',
         'libgeodot', PathVariable.PathAccept))
opts.Add(PathVariable('osgeo_path',
         "(Windows only) path to OSGeo installation", "", PathVariable.PathAccept))

# only support 64 at this time..
bits = 64

# Updates the environment with the option variables.
opts.Update(env)

# Process some arguments
if env['use_llvm']:
    env['CC'] = 'clang'
    env['CXX'] = 'clang++'

if env['compiledb']:
    env.CompilationDatabase()

if env['platform'] == '':
    print("No valid target platform selected.")
    quit()


# Build the extractor libraries (web builds pass the emscripten toolchain too,
# and `target=`, so the -O2 -g3 vs -O3 split is consistent with the final link)
rte_args = "platform=" + env['platform'] + " target=" + env['target'] + " osgeo_path=" + env['osgeo_path']
subprocess.call(
    "cd " + rte_cpp_path + " && scons " + rte_args,
    shell=True)
vector_args = "platform=" + env['platform'] + " target=" + env['target'] + " osgeo_path=" + env['osgeo_path']
subprocess.call(
    "cd " + vector_cpp_path + " && scons " + vector_args,
    shell=True)

# For reference:
# - CCFLAGS are compilation flags shared between C and C++
# - CFLAGS are for C-specific compilation flags
# - CXXFLAGS are for C++-specific compilation flags
# - CPPFLAGS are for pre-processor flags
# - CPPDEFINES are for pre-processor defines
# - LINKFLAGS are for linking flags

env.Append(CXXFLAGS=['-std=c++17'])

if env["target"] == "debug":
    env.Append(CPPDEFINES=["DEBUG_ENABLED"])

if env["precision"] == "double":
    env.Append(CPPDEFINES=["REAL_T_IS_DOUBLE"])

# Check our platform specifics
if env['platform'] == "macos":
    env['target_path'] += 'macos/'
    cpp_library += '.macos'
    gdal_lib_name = 'gdal'

    env.Append(LINKFLAGS=['-arch', env['arch']])

    if env['target'] in ('debug', 'd'):
        env.Append(CCFLAGS=['-g', '-O2'])
    else:
        env.Append(CCFLAGS=['-g', '-O3'])

    env.Append(LIBPATH=[os.path.join(env['osgeo_path'], "lib")])
    env.Append(CPPPATH=[os.path.join(env['osgeo_path'], "include")])
    env.Append(CPPDEFINES=["MACOS_ENABLED"])
    env.Append(CPPDEFINES=["HOT_RELOAD_ENABLED"])

elif env['platform'] in ('x11', 'linux'):
    env['target_path'] += 'x11/'
    cpp_library += '.linux'
    gdal_lib_name = 'gdal'

    env.Append(LINKFLAGS=[
        '-Wl,--disable-new-dtags,-rpath,\'$$ORIGIN\''
    ])

    if env['target'] in ('debug', 'd'):
        env.Append(CCFLAGS=['-fPIC', '-g3', '-Og'])
    else:
        env.Append(CCFLAGS=['-fPIC', '-g', '-O3'])

    # Arch needs different includes!
    import distro
    if distro.like() == "arch" or distro.id() == "arch":
        env.Append(CPPDEFINES=["_ARCH"])

elif env['platform'] == "windows":
    env['target_path'] += 'win64/'
    env['target_name'] += ".dll"
    env.Append(LINKFLAGS=['-static-libgcc', '-static-libstdc++', '-static'])
    cpp_library += '.windows'
    gdal_lib_name = 'gdal.dll'

    # Set the compiler to MinGW (is this command valid on native Windows too?)
    env.Replace(CXX=['x86_64-w64-mingw32-g++'])

    env.Append(CCFLAGS=['-fPIC', '-g'])

    gdal_include_path = os.path.join(env['osgeo_path'], "include")
    env.Append(CPPPATH=[gdal_include_path])

elif env['platform'] == "web":
    # Emscripten WebAssembly build. The GDAL dependencies come from the
    # static wasm prefix built in DockerfileEmscripten (/opt/gdal-wasm).
    # Keep in sync with godot-cpp/tools/web.py + common_compiler_flags.py.
    env.Replace(CC=['emcc'])
    env.Replace(CXX=['em++'])
    env.Replace(AR=['emar'])
    env.Replace(RANLIB=['emranlib'])

    env['target_path'] += 'web/'
    if env['target'] in ('debug', 'd'):
        env['target_name'] = 'libgeodot.web.template_debug.wasm32.nothreads.wasm'
    else:
        env['target_name'] = 'libgeodot.web.template_release.wasm32.nothreads.wasm'
    if env['precision'] == "double":
        env['target_name'] = env['target_name'].replace('wasm32', 'wasm32.double')

    env.Append(CPPDEFINES=["WEB_ENABLED", "UNIX_ENABLED"])
    if env['target'] in ('debug', 'd'):
        env.Append(CCFLAGS=["-O2", "-g3", "-gdwarf-4"])
        env.Append(LINKFLAGS=["-g3", "-gdwarf-4"])
    else:
        env.Append(CCFLAGS=["-O3"])
    # The final wasm-ld side-module link only takes relocatable objects, so the
    # plugin objects must be compiled PIC (matches every other platform where
    # -fPIC is in CCFLAGS). Side modules already imply PIC in emcc, but the
    # explicit flag keeps the requirement local and visible.
    env.Append(CCFLAGS=["-fPIC"])
    # Side module (shared as wasm); BigInt conversion must match Godot's build.
    env.Append(CCFLAGS=["-sSIDE_MODULE=1", "-sSUPPORT_LONGJMP=wasm", "-fno-exceptions"])
    env.Append(LINKFLAGS=["-sSIDE_MODULE=1", "-sSUPPORT_LONGJMP=wasm", "-sWASM_BIGINT"])
    # full LTO (godot-cpp web always resolves "auto" -> full)
    env.Append(CCFLAGS=["-flto"])
    env.Append(LINKFLAGS=["-flto"])

    # GDAL (self-contained static prefix, DockerfileEmscripten). On web the
    # final wasm-ld does not follow a static archive's own dependencies, so
    # every dep GDAL references is pulled in explicitly AFTER it, in
    # dependency order. Non-web platforms link GDAL dynamically and need
    # nothing extra, so only web sets gdal_deps_libs.
    gdal_lib_name = 'gdal'
    gdal_deps_libs = ['proj', 'sqlite3', 'curl',
                     'ssl', 'crypto', 'png', 'jpeg', 'expat', 'z']
    env.Append(LIBPATH=[os.path.join(env['osgeo_path'], "lib")])
    env.Append(CPPPATH=[os.path.join(env['osgeo_path'], "include")])

    # The final godot-cpp static lib name is emitted by its own SConstruct
    # (tools/godotcpp.py: suffix construction): libgodot-cpp.web.
    # template_debug[.double].wasm32.nothreads.a. Override cpp_library here,
    # so the generic suffix block below is harmless for web.
    cpp_library = 'libgodot-cpp.web'
    if env['target'] in ('debug', 'd'):
        cpp_library += '.template_debug'
    else:
        cpp_library += '.template_release'
    if env['precision'] == "double":
        cpp_library += '.double'
    cpp_library += '.wasm32'
    if not env['threads']:
        cpp_library += '.nothreads'

# Build the final godot-cpp library name for the non-web platforms.
# A web build already holds the complete "libgodot-cpp.web.template_*.
# wasm32[.double].nothreads" name set in its branch above.
if env['platform'] != "web":
    if env['target'] in ('debug', 'd'):
        cpp_library += '.template_debug'
    else:
        cpp_library += '.template_release'

    if env['precision'] == "double":
        cpp_library += '.double'

    if env['platform'] == "macos":
        if env['arch'] == "x86_64":
            cpp_library += ".universal"
        else:
            cpp_library += ".arm64"
    else:
        cpp_library += '.x86_' + str(bits)

# make sure our binding library is properly includes
env.Append(CPPPATH=['.', godot_headers_path, cpp_bindings_path + 'include/',
           cpp_bindings_path + 'gen/include/', rte_cpp_path, vector_cpp_path])
env.Append(LIBPATH=[cpp_bindings_path + 'bin/', rte_libpath,
           vector_libpath, os.path.join(env['osgeo_path'], "lib")])
env.Append(LIBS=[cpp_library, rte_library, vector_library,
                gdal_lib_name] + (gdal_deps_libs or []))

# tweak this if you want to use different folders, or more folders, to store your source code in.
env.Append(CPPPATH=['src/'])
env.Append(CPPPATH=['src/global/'])
sources = Glob('src/*.cpp')

library = env.SharedLibrary(
    target=env['target_path'] + env['target_name'], source=sources)

# Generates help for the -h scons option.
Help(opts.GenerateHelpText(env))
