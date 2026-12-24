# Include the recipe of every package of this external tree.
include $(sort $(wildcard $(BR2_EXTERNAL_EMBLAB_PATH)/package/*/*.mk))
