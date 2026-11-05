ARCHS := arm64
TARGET := iphone:clang:16.5:15.0
include $(THEOS)/makefiles/common.mk

TWEAK_NAME = PhantomCam

PhantomCam_FILES = Tweak.x PCFrameSource.m PCFrameInjector.m PCPanel.m PCBubble.m PCGesture.m PCConfig.m PCIPC.m
PhantomCam_FRAMEWORKS = UIKit Foundation AVFoundation CoreMedia CoreVideo CoreImage Accelerate PhotosUI Metal
PhantomCam_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -Wno-unused-variable

include $(THEOS_MAKE_PATH)/tweak.mk
