import 'package:flutter/material.dart';

class Blank extends StatelessWidget {
  Blank({super.key, this.w, this.h});

  Blank.vertical(
    double? h,
  ) : this(h: h);

  Blank.horizontal(
    double? w,
  ) : this(w: w);

  double? w;
  double? h;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: h,
      width: w,
    );
  }
}
