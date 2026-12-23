import 'package:flutter/material.dart';
import 'package:transientmobile/components/common/comWidget.dart';
import 'package:transientmobile/components/music/playing_bars.dart';
import 'package:transientmobile/utils/NetImage.dart';
import 'package:transientmobile/utils/reqUrl.dart';

class MusCardTit extends StatelessWidget {
  MusCardTit({
    super.key,
    required this.tit,
    this.showArrow = true,
    this.disableTrailBtn = false,
    this.padding = const EdgeInsets.only(top: 5, bottom: 10),
    this.trailTxt,
    this.trailWidget,
    this.subTit,
    this.titClick,
    this.trailClick,
  });

  String tit;
  String? subTit;
  bool showArrow;
  bool disableTrailBtn;
  EdgeInsetsGeometry padding;
  String? trailTxt;
  Widget? trailWidget;
  VoidCallback? trailClick;
  VoidCallback? titClick;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurfaceVariant.withValues(alpha: .7);
    return Padding(
      padding: padding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: titClick,
            child: Row(
              children: [
                Text(
                  tit,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (subTit != null)
                  Text(subTit!, style: TextStyle(color: muted)),
                Blank(w: 5),
                if (showArrow)
                  Icon(Icons.chevron_right_rounded, size: 22, color: muted),
              ],
            ),
          ),
          if (trailWidget != null)
            trailWidget!
          else if (trailTxt != null)
            TextButton(
              onPressed: () {
                if (disableTrailBtn) return;
                trailClick?.call();
              },
              child: Text(
                trailTxt!,
                style: TextStyle(
                  color: disableTrailBtn ? muted : colors.primary,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MusCardListCls {
  String id;
  String? img;
  String tit;
  String? subTit;

  MusCardListCls({required this.id, this.img, required this.tit, this.subTit});
}

class MusCardList<T> extends StatelessWidget {
  MusCardList({
    super.key,
    required this.items,
    required this.cardBuilder,
    this.onClick,
    this.playId,
    this.isPlaying = false,
    this.loading = false,
    this.isError = false,
    this.boxHeight = 200,
    this.imgSize = const Size.square(150),
    this.emptyText = '暂无记录',
    this.errorText = '加载失败',
    this.onRetry,
    bool? isEmpty,
  }) : isEmpty = isEmpty ?? items.isEmpty;

  final bool loading;
  final bool isError;
  final double boxHeight;
  final Size imgSize;
  final String emptyText;
  final String errorText;
  final VoidCallback? onRetry;
  final bool isEmpty;
  final String? playId;
  final bool isPlaying;
  final List<T> items;
  final MusCardListCls Function(T item) cardBuilder;
  final void Function(T item, int index)? onClick;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurfaceVariant.withValues(alpha: .7);
    if (isEmpty && isError && !loading) {
      return onRetry == null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(errorText, style: TextStyle(color: colors.error)),
            )
          : TextButton(onPressed: onRetry, child: Text(errorText));
    }
    if (isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: loading
            ? const CircularProgressIndicator()
            : Text(emptyText, style: TextStyle(color: colors.onSurfaceVariant)),
      );
    }
    final total = items.length;
    final background = BoxDecoration(
      gradient: LinearGradient(
        colors: [colors.surfaceContainerHighest, colors.primaryContainer],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    );
    return SizedBox(
      height: boxHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        separatorBuilder: (_, __) => const SizedBox(width: 15),
        itemCount: total,
        itemBuilder: (BuildContext ctx, int i) {
          final item = items[i];
          final it = cardBuilder(item);
          final cover = it.img.coverUrl();
          final selected = playId == it.id;
          final placeholder = DecoratedBox(
            decoration: background,
            child: selected
                ? null
                : Center(
                    child: Icon(
                      Icons.music_note,
                      size: 35,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
          );
          return SizedBox(
            width: imgSize.width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: onClick == null ? null : () => onClick!(item, i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: imgSize.width,
                      height: imgSize.height,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (cover.isEmpty)
                            placeholder
                          else
                            NetImage(
                              url: cover,
                              cache: true,
                              fit: BoxFit.cover,
                              loadingWidget: (_, __) => placeholder,
                              errorWidget: (_, __, ___) => placeholder,
                            ),
                          if (selected)
                            ColoredBox(
                              color: Colors.black.withValues(alpha: .35),
                              child: Center(
                                child: isPlaying
                                    ? const PlayingBars(
                                        color: Colors.white,
                                        size: 35,
                                      )
                                    : const Icon(
                                        Icons.pause_rounded,
                                        color: Colors.white,
                                        size: 35,
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                Blank(h: 5),
                Text(
                  it.tit,
                  style: TextStyle(
                    color: selected && isPlaying ? colors.primary : null,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (it.subTit != null)
                  Text(
                    it.subTit!,
                    style: TextStyle(color: muted, fontSize: 10),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class MusCardCom extends StatelessWidget {
  MusCardCom({
    super.key,
    this.margin = const EdgeInsets.symmetric(),
    this.header,
    required this.content,
  });

  EdgeInsetsGeometry margin;
  Widget? header;
  Widget content;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Column(children: [?header, content]),
    );
  }
}
