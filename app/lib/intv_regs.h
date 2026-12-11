// The register block of the Intellivision as the application uses it.
// Source: cores/intv/trx/intv_regs.v and cores/intv/app/gateware.toml.
#ifndef COREAPP_INTV_REGS_H
#define COREAPP_INTV_REGS_H

#include "drvtab.h"
#define INTV_OFS(addr)  ((addr) - DRV_ident_ADDR)

#define INTV_CTRL         INTV_OFS(DRV_machine_ctrl_ADDR)
#define INTV_CTRL_HOLD    DRV_machine_ctrl_reset_hold_MASK
#define INTV_STATUS       INTV_OFS(DRV_machine_status_ADDR)
#define INTV_ST_HELD      DRV_machine_status_held_MASK

#define INTV_STR_ADDR     INTV_OFS(DRV_stream_addr_ADDR)
#define INTV_STR_INDEX    INTV_OFS(DRV_stream_index_ADDR)
#define INTV_STR_CTRL     INTV_OFS(DRV_stream_ctrl_ADDR)
#define INTV_STR_DOWN     DRV_stream_ctrl_download_MASK
#define INTV_STR_DATA     INTV_OFS(DRV_stream_data_ADDR)
#define INTV_STR_STAT     INTV_OFS(DRV_stream_stat_ADDR)
#define INTV_STR_FULL     DRV_stream_stat_full_MASK
#define INTV_STR_QUEUED   DRV_stream_stat_queued_MASK

#define INTV_FB_LATEST    INTV_OFS(DRV_video_fb_latest_ADDR)
#define INTV_FRAME_SEQ    INTV_OFS(DRV_video_frame_seq_ADDR)
#define INTV_FB_BASE      INTV_OFS(DRV_video_fb_base_ADDR)
#define INTV_FB_STRIDE    INTV_OFS(DRV_video_fb_stride_ADDR)
#define INTV_FB_ADDR          DRV_video_fb_base_reset
#define INTV_FB_STRIDE_BYTES  DRV_video_fb_stride_reset

#define INTV_ECS          INTV_OFS(DRV_cfg_ecs_ADDR)
#define INTV_VOICE        INTV_OFS(DRV_cfg_voice_ADDR)
#define INTV_MAP          INTV_OFS(DRV_cfg_map_ADDR)
#define INTV_FORMAT       INTV_OFS(DRV_cfg_format_ADDR)
#define INTV_SWAP         INTV_OFS(DRV_cfg_swap_ADDR)

#define INTV_SYS_BYTES    36864u
#define INTV_EXEC_BYTES   8192u
#define INTV_GROM_BYTES   2048u
#define INTV_VOICE_BYTES  2048u
#define INTV_ECS_BYTES    24576u
#define INTV_CART_MAX     65536u

#define INTV_OFF_EXEC     0u
#define INTV_OFF_GROM     8192u
#define INTV_OFF_VOICE    10240u
#define INTV_OFF_ECS      12288u

#endif
