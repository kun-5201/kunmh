TARGET := iphone:clang:latest:14.0
ARCHS = arm64 arm64e

INSTALL_TARGET_PROCESSES = Aweme

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DouyinBubble
DouyinBubble_FILES = Tweak.xm
DouyinBubble_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
