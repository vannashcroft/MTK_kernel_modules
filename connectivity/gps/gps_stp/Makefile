export AUTOCONF_H=$(O)/include/generated/autoconf.h

MTK_MODULES_ROOT ?= $(O)/../vendor/mediatek/kernel_modules
extra_symbols := $(abspath $(MTK_MODULES_ROOT)/connectivity/common/Module.symvers)

all: PRIVATE_SYSMBOLS := $(extra_symbols)
all:
	$(MAKE) -C $(KERNEL_SRC) M=$(M) modules $(KBUILD_OPTIONS) KBUILD_EXTRA_SYMBOLS="$(PRIVATE_SYSMBOLS)"

modules_install:
	$(MAKE) M=$(M) -C $(KERNEL_SRC) modules_install

clean:
	$(MAKE) -C $(KERNEL_SRC) M=$(M) clean
