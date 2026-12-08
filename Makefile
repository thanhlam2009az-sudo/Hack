export TARGET = iphone:clang:latest:14.0
export ARCHS = arm64 arm64e
export DEBUG = 0
export FINALPACKAGE = 1
export ADDITIONAL_OBJCFLAGS = -fobjc-arc

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AudioSessionFix

AudioSessionFix_FILES = Tweak.xm $(wildcard src/*.mm)
AudioSessionFix_CFLAGS = -fobjc-arc -O2 -fvisibility=hidden \
                         -Wno-unused-function -Wno-unused-variable -Wno-deprecated-declarations \
                         -I$(THEOS_PROJECT_DIR)/src
AudioSessionFix_FRAMEWORKS = Foundation UIKit QuartzCore CoreGraphics
AudioSessionFix_LIBRARIES = substrate
AudioSessionFix_INSTALL_PATH = /Library/MobileSubstrate/DynamicLibraries

include $(THEOS_MAKE_PATH)/tweak.mk
