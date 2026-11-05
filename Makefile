ARCHS := arm64
TARGET := iphone:clang:16.5:15.0
ARCHS := arm64
# Empty THEOS_PACKAGE_SCHEME = rootful layout (standard /) — correct for
# Dopamine 3.x on iOS 17.0.x. For a rootless jailbreak build instead:
#   THEOS_PACKAGE_SCHEME=rootless make package FINALPACKAGE=1

include $(THEOS)/makefiles/common.mk

SUBPROJECTS += tweak helper app
include $(THEOS_MAKE_PATH)/aggregate.mk
