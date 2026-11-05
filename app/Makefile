ARCHS := arm64
TARGET := iphone:clang:16.5:15.0
include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = PhantomCam

PhantomCam_FILES = main.m PCAppAppDelegate.m PCAppMainVC.m PCConfig.m PCIPC.m
PhantomCam_FRAMEWORKS = UIKit Foundation AVFoundation PhotosUI Photos CoreMedia CoreImage UniformTypeIdentifiers
PhantomCam_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
PhantomCam_INSTALL_PATH = /Applications
PhantomCam_CODESIGN_FLAGS = -Sent.plist
PhantomCam_RESOURCE_DIRS = Resources

include $(THEOS_MAKE_PATH)/application.mk
