# iPad 2 = armv7. SDK 11.4 to compile, iOS 9.0 minimum. Run ./build-libs.sh once before the first build.
ARCHS = armv7
TARGET := iphone:clang:11.4:9.0
THEOS_PLATFORM_DEB_COMPRESSION_TYPE = gzip
INSTALL_TARGET_PROCESSES = AniFeed

include $(THEOS)/makefiles/common.mk

# SDK 11.4 lists the network classes in Foundation and in CFNetwork, but iOS 9 only has them in CFNetwork.
# The first library listed wins, and Theos always starts with Foundation, so CFNetwork has to go in before.
# Without this line the app closes as soon as it opens. tools/check_imports.py finds this kind of problem.
_THEOS_INTERNAL_LDFLAGS += -framework CFNetwork

APPLICATION_NAME = AniFeed
AniFeed_FILES = $(wildcard App/*.m) $(wildcard App/*.mm) $(wildcard Engine/*.cpp)
AniFeed_RESOURCE_DIRS = Res
AniFeed_FRAMEWORKS = UIKit CoreGraphics QuartzCore Security AVFoundation AudioToolbox AVKit CoreMedia SystemConfiguration
AniFeed_USE_MODULES = 0
AniFeed_CFLAGS = -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers -Werror=unguarded-availability
AniFeed_OBJCFLAGS = -fobjc-arc
AniFeed_OBJCCFLAGS = -fobjc-arc
# These defines must match the ones used to build lib/libtorrent.a.
AniFeed_CCFLAGS = -std=c++14 -isystem lib/libtorrent-include -isystem lib/boost-include -isystem lib/ffmpeg-include \
	-DTORRENT_ABI_VERSION=2 -DTORRENT_NO_DEPRECATE -DTORRENT_DISABLE_LOGGING \
	-DBOOST_ASIO_ENABLE_CANCELIO -DBOOST_ASIO_HAS_STD_CHRONO \
	-DBOOST_MULTI_INDEX_DISABLE_SERIALIZATION -DBOOST_ALL_NO_LIB -D_FILE_OFFSET_BITS=64 -DNDEBUG
# Link against iOS 9.3's own C++ library lists, not the ones from SDK 11.4.
AniFeed_LDFLAGS = lib/libtorrent.a lib/ff/libavcodec.a lib/ff/libswresample.a lib/ff/libavutil.a -lz \
	-nostdlib++ lib/libc++abi.tbd lib/libc++.tbd -Wl,-dead_strip

include $(THEOS_MAKE_PATH)/application.mk
