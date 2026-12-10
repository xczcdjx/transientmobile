extension ImgAssets on String {
  String imgStr({String affix = ".png"}) =>
      "assets/images/$this$affix";
}
