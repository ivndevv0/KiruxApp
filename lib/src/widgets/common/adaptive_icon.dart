import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

final Map<int, IconData> _cupertinoIconByMaterialCodePoint = {
  Icons.add_rounded.codePoint: CupertinoIcons.add,
  Icons.add_circle_outline.codePoint: CupertinoIcons.add_circled,
  Icons.add_circle_outline_rounded.codePoint: CupertinoIcons.add_circled,
  Icons.account_circle_outlined.codePoint: CupertinoIcons.person_crop_circle,
  Icons.account_circle_rounded.codePoint:
      CupertinoIcons.person_crop_circle_fill,
  Icons.arrow_back_ios_new_rounded.codePoint: CupertinoIcons.back,
  Icons.arrow_back_rounded.codePoint: CupertinoIcons.back,
  Icons.arrow_downward_rounded.codePoint: CupertinoIcons.arrow_down,
  Icons.arrow_forward_ios_rounded.codePoint: CupertinoIcons.forward,
  Icons.arrow_forward_rounded.codePoint: CupertinoIcons.forward,
  Icons.arrow_outward_rounded.codePoint: CupertinoIcons.arrow_up_right,
  Icons.arrow_upward_rounded.codePoint: CupertinoIcons.arrow_up,
  Icons.archive_rounded.codePoint: CupertinoIcons.archivebox,
  Icons.bookmark_border_rounded.codePoint: CupertinoIcons.bookmark,
  Icons.bookmark_rounded.codePoint: CupertinoIcons.bookmark_solid,
  Icons.calendar_month_rounded.codePoint: CupertinoIcons.calendar,
  Icons.calendar_today_rounded.codePoint: CupertinoIcons.calendar,
  Icons.camera_alt.codePoint: CupertinoIcons.camera,
  Icons.camera_alt_rounded.codePoint: CupertinoIcons.camera_fill,
  Icons.chat_bubble_outline_rounded.codePoint: CupertinoIcons.chat_bubble,
  Icons.chat_bubble_rounded.codePoint: CupertinoIcons.chat_bubble_fill,
  Icons.check.codePoint: CupertinoIcons.check_mark,
  Icons.check_circle.codePoint: CupertinoIcons.check_mark_circled_solid,
  Icons.check_circle_outline_rounded.codePoint:
      CupertinoIcons.check_mark_circled,
  Icons.check_circle_rounded.codePoint: CupertinoIcons.check_mark_circled_solid,
  Icons.check_rounded.codePoint: CupertinoIcons.check_mark,
  Icons.chevron_left_rounded.codePoint: CupertinoIcons.chevron_left,
  Icons.chevron_right_rounded.codePoint: CupertinoIcons.chevron_right,
  Icons.clear.codePoint: CupertinoIcons.clear,
  Icons.clear_rounded.codePoint: CupertinoIcons.clear,
  Icons.close.codePoint: CupertinoIcons.clear,
  Icons.close_rounded.codePoint: CupertinoIcons.clear,
  Icons.cloud_rounded.codePoint: CupertinoIcons.cloud,
  Icons.delete_forever_rounded.codePoint: CupertinoIcons.delete_solid,
  Icons.delete_outline.codePoint: CupertinoIcons.delete,
  Icons.delete_outline_rounded.codePoint: CupertinoIcons.delete,
  Icons.delete_sweep_rounded.codePoint: CupertinoIcons.delete_solid,
  Icons.done_rounded.codePoint: CupertinoIcons.check_mark,
  Icons.edit_rounded.codePoint: CupertinoIcons.pencil,
  Icons.email_outlined.codePoint: CupertinoIcons.mail,
  Icons.error_outline_rounded.codePoint: CupertinoIcons.info,
  Icons.favorite_border_rounded.codePoint: CupertinoIcons.heart,
  Icons.favorite_rounded.codePoint: CupertinoIcons.heart_fill,
  Icons.flag_outlined.codePoint: CupertinoIcons.flag,
  Icons.flag_rounded.codePoint: CupertinoIcons.flag_fill,
  Icons.groups_outlined.codePoint: CupertinoIcons.person_2,
  Icons.groups_rounded.codePoint: CupertinoIcons.person_2_fill,
  Icons.home_outlined.codePoint: CupertinoIcons.home,
  Icons.home_rounded.codePoint: CupertinoIcons.home,
  Icons.info_outline_rounded.codePoint: CupertinoIcons.info,
  Icons.info_rounded.codePoint: CupertinoIcons.info_circle,
  Icons.link_rounded.codePoint: CupertinoIcons.link,
  Icons.location_on_rounded.codePoint: CupertinoIcons.location,
  Icons.lock_open_rounded.codePoint: CupertinoIcons.lock_open,
  Icons.lock_outline_rounded.codePoint: CupertinoIcons.lock,
  Icons.lock_outlined.codePoint: CupertinoIcons.lock,
  Icons.lock_rounded.codePoint: CupertinoIcons.lock_fill,
  Icons.logout.codePoint: CupertinoIcons.square_arrow_right,
  Icons.logout_rounded.codePoint: CupertinoIcons.square_arrow_right,
  Icons.mail_outline_rounded.codePoint: CupertinoIcons.mail,
  Icons.mail_rounded.codePoint: CupertinoIcons.mail_solid,
  Icons.mic_rounded.codePoint: CupertinoIcons.mic,
  Icons.more_horiz.codePoint: CupertinoIcons.ellipsis,
  Icons.more_horiz_rounded.codePoint: CupertinoIcons.ellipsis,
  Icons.more_vert_rounded.codePoint: CupertinoIcons.ellipsis,
  Icons.music_note_rounded.codePoint: CupertinoIcons.music_note,
  Icons.notifications_active_rounded.codePoint: CupertinoIcons.bell_fill,
  Icons.notifications_none_rounded.codePoint: CupertinoIcons.bell,
  Icons.notifications_off_rounded.codePoint: CupertinoIcons.bell_slash,
  Icons.notifications_rounded.codePoint: CupertinoIcons.bell,
  Icons.pause_rounded.codePoint: CupertinoIcons.pause,
  Icons.person.codePoint: CupertinoIcons.person,
  Icons.person_add_alt_1_rounded.codePoint: CupertinoIcons.person_add,
  Icons.person_add_rounded.codePoint: CupertinoIcons.person_add,
  Icons.person_outline.codePoint: CupertinoIcons.person,
  Icons.person_outline_rounded.codePoint: CupertinoIcons.person,
  Icons.person_rounded.codePoint: CupertinoIcons.person_fill,
  Icons.photo_camera_rounded.codePoint: CupertinoIcons.camera,
  Icons.photo_library_rounded.codePoint: CupertinoIcons.photo,
  Icons.photo_rounded.codePoint: CupertinoIcons.photo,
  Icons.play_arrow_rounded.codePoint: CupertinoIcons.play_arrow,
  Icons.play_circle_fill_rounded.codePoint: CupertinoIcons.play_arrow_solid,
  Icons.play_circle_filled_rounded.codePoint: CupertinoIcons.play_arrow_solid,
  Icons.refresh_rounded.codePoint: CupertinoIcons.refresh,
  Icons.remove_circle_outline.codePoint: CupertinoIcons.minus_circled,
  Icons.remove_circle_outline_rounded.codePoint: CupertinoIcons.minus_circled,
  Icons.search.codePoint: CupertinoIcons.search,
  Icons.search_rounded.codePoint: CupertinoIcons.search,
  Icons.send_rounded.codePoint: CupertinoIcons.paperplane,
  Icons.settings_outlined.codePoint: CupertinoIcons.settings,
  Icons.settings_rounded.codePoint: CupertinoIcons.settings,
  Icons.share_outlined.codePoint: CupertinoIcons.share,
  Icons.share_rounded.codePoint: CupertinoIcons.share,
  Icons.star.codePoint: CupertinoIcons.star,
  Icons.star_outline_rounded.codePoint: CupertinoIcons.star,
  Icons.star_rounded.codePoint: CupertinoIcons.star_fill,
  Icons.tag_rounded.codePoint: CupertinoIcons.tag,
  Icons.thumb_up_outlined.codePoint: CupertinoIcons.hand_thumbsup,
  Icons.thumb_up_rounded.codePoint: CupertinoIcons.hand_thumbsup_fill,
  Icons.verified.codePoint: CupertinoIcons.checkmark_seal,
  Icons.verified_rounded.codePoint: CupertinoIcons.checkmark_seal_fill,
  Icons.videocam_outlined.codePoint: CupertinoIcons.video_camera,
  Icons.videocam_rounded.codePoint: CupertinoIcons.video_camera_solid,
  Icons.visibility.codePoint: CupertinoIcons.eye,
  Icons.visibility_off.codePoint: CupertinoIcons.eye_slash,
  Icons.visibility_off_rounded.codePoint: CupertinoIcons.eye_slash,
  Icons.visibility_rounded.codePoint: CupertinoIcons.eye,
  Icons.volume_off_rounded.codePoint: CupertinoIcons.volume_off,
  Icons.volume_up_rounded.codePoint: CupertinoIcons.volume_up,
  Icons.warning_amber_rounded.codePoint: CupertinoIcons.exclamationmark_triangle,
  Icons.warning_rounded.codePoint: CupertinoIcons.exclamationmark_triangle,
};

class AdaptiveIcon extends StatelessWidget {
  final IconData? icon;
  final double? size;
  final double? fill;
  final double? weight;
  final double? grade;
  final double? opticalSize;
  final Color? color;
  final List<Shadow>? shadows;
  final String? semanticLabel;
  final TextDirection? textDirection;
  final bool? applyTextScaling;

  const AdaptiveIcon(
    this.icon, {
    super.key,
    this.size,
    this.fill,
    this.weight,
    this.grade,
    this.opticalSize,
    this.color,
    this.shadows,
    this.semanticLabel,
    this.textDirection,
    this.applyTextScaling,
  });

  @override
  Widget build(BuildContext context) {
    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final displayIcon = isIOS && icon != null
        ? _cupertinoIconByMaterialCodePoint[icon!.codePoint] ?? icon
        : icon;

    return Icon(
      displayIcon,
      size: size,
      fill: fill,
      weight: weight,
      grade: grade,
      opticalSize: opticalSize,
      color: color,
      shadows: shadows,
      semanticLabel: semanticLabel,
      textDirection: textDirection,
      applyTextScaling: applyTextScaling,
    );
  }
}
