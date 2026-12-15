import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../theme/app_theme.dart';

class TrendingTopic {
  final String id;
  final String hashtag;
  final int postCount;
  final String? category;

  TrendingTopic({
    required this.id,
    required this.hashtag,
    required this.postCount,
    this.category,
  });

  factory TrendingTopic.fromJson(Map<String, dynamic> json) {
    return TrendingTopic(
      id: json['id']?.toString() ?? '',
      hashtag: json['hashtag']?.toString() ?? json['name']?.toString() ?? '',
      postCount: json['post_count'] ?? json['count'] ?? 0,
      category: json['category']?.toString(),
    );
  }
}

class TrendingTopicsWidget extends StatelessWidget {
  final List<TrendingTopic> topics;
  final ValueChanged<String>? onTopicTap;

  const TrendingTopicsWidget({
    super.key,
    required this.topics,
    this.onTopicTap,
  });

  @override
  Widget build(BuildContext context) {
    if (topics.isEmpty) return const SizedBox.shrink();

    final colors = AppColors.of(context);
    final bgColor = colors.card;
    final textColor = colors.text;
    final subColor = colors.subtext;

    return Container(
      color: bgColor,
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: AdaptiveIcon(
                    Icons.trending_up_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Tendencias',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          ...topics.take(5).map((topic) => _TrendingItem(
                topic: topic,
                textColor: textColor,
                subColor: subColor,
                onTap: () => onTopicTap?.call(topic.hashtag),
              )),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _TrendingItem extends StatelessWidget {
  final TrendingTopic topic;
  final Color textColor;
  final Color subColor;
  final VoidCallback onTap;

  const _TrendingItem({
    required this.topic,
    required this.textColor,
    required this.subColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 28,
              alignment: Alignment.center,
              child: Text(
                '#',
                style: TextStyle(
                  color: colors.primary.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topic.hashtag.startsWith('#')
                        ? topic.hashtag
                        : '#${topic.hashtag}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${AppTheme.formatCount(topic.postCount)} publicaciones',
                    style: TextStyle(
                      fontSize: 12,
                      color: subColor,
                    ),
                  ),
                ],
              ),
            ),
            if (topic.category != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.inputBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border.withValues(alpha: 0.5)),
                ),
                child: Text(
                  topic.category!,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: subColor,
                  ),
                ),
              ),
            const SizedBox(width: 4),
            AdaptiveIcon(
              Icons.more_horiz,
              size: 18,
              color: subColor.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }
}