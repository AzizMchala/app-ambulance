import 'package:flutter/material.dart';

const bodyStyles = {
  'VAN': 'Fourgon',
  'SEDAN': 'Berline',
  'SUV': 'SUV 4×4',
  'PICKUP': 'Pick-up',
};

class AmbulanceImage extends StatelessWidget {
  const AmbulanceImage({
    super.key,
    this.thumbnail = false,
    this.transparent = false,
    this.height = 164,
    this.bodyStyle = 'VAN',
  });

  final bool thumbnail, transparent;
  final double height;
  final String bodyStyle;
  String get asset => switch (bodyStyle) {
    'SEDAN' => 'assets/vehicles/sedan-tn.png',
    'SUV' => 'assets/vehicles/suv-tn.png',
    'PICKUP' => 'assets/vehicles/pickup-tn.png',
    _ => 'assets/vehicles/ambulance-tn.png',
  };

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: thumbnail ? 46 : height,
      width: thumbnail ? 66 : double.infinity,
      padding: EdgeInsets.all(thumbnail ? 3 : 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(thumbnail ? 10 : 16),
        gradient: transparent
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const [Color(0xff30445e), Color(0xff182433)]
                    : const [Color(0xfff3f8fe), Color(0xffdbeaf7)],
              ),
      ),
      child: Image.asset(
        asset,
        fit: BoxFit.contain,
        cacheWidth: thumbnail ? 198 : 960,
        excludeFromSemantics: thumbnail,
        semanticLabel: thumbnail
            ? null
            : 'Ambulance tunisienne • ${bodyStyles[bodyStyle]}',
      ),
    );
  }
}
