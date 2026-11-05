ARCHS := arm64
TARGET := iphone:clang:16.5:15.0
include $(THEOS)/makefiles/common.mk

TOOL_NAME = PhantomCamHelper

PhantomCamHelper_FILES = main.m PCConfig.m
PhantomCamHelper_FRAMEWORKS = Foundation
PhantomCamHelper_INSTALL_PATH = /usr/bin
PhantomCamHelper_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/tool.mk
