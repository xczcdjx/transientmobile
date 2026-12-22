import 'package:flutter/material.dart';
import 'package:transientmobile/components/common/comWidget.dart';
import 'package:transientmobile/utils/NetImage.dart';

class MusCardTit extends StatelessWidget {
  MusCardTit({
    super.key,
    required this.tit,
    this.showArrow = true,
    this.padding = const EdgeInsets.only(top: 5,bottom: 10),
    this.trailTxt,
    this.titClick,
    this.trailClick,
  });

  String tit;
  bool showArrow;
  EdgeInsetsGeometry padding;
  String? trailTxt;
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
                Blank(w: 5),
                if (showArrow)
                  Icon(Icons.chevron_right_rounded, size: 22, color: muted),
              ],
            ),
          ),
          if (trailTxt != null)
            TextButton(
              onPressed: trailClick,
              child: Text(
                trailTxt!,
                style: TextStyle(color: colors.primary, fontSize: 12),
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

class MusCardList extends StatelessWidget {
  MusCardList({super.key, this.items = const [], this.onClick});

  List<MusCardListCls> items;
  Function(MusCardListCls item, int index)? onClick;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurfaceVariant.withValues(alpha: .7);
    final total = items.length;
    return SizedBox(
      height: 200,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        separatorBuilder: (_, __) => const SizedBox(width: 15),
        itemCount: total,
        itemBuilder: (BuildContext ctx, int i) {
          final it = items[i];
          return SizedBox(
            width: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () {
                    onClick?.call(it, i);
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: it.img == null
                        ? Container(
                            height: 150,
                            width: 150,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  colors.onSurfaceVariant.withValues(
                                    alpha: 0.2,
                                  ),
                                  colors.onSurfaceVariant.withValues(
                                    alpha: 0.6,
                                  ),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: const Center(
                              child: Icon(Icons.music_note, size: 35),
                            ),
                          )
                        : NetImage(
                            url: it.img!,
                            cache: true,
                            width: 150,
                            height: 150,
                          ),
                  ),
                ),
                Blank(h: 5),
                Text(
                  it.tit,
                  style: const TextStyle(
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
