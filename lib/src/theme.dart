part of '../main.dart';

const ink = Color(0xff152947);
const accent = Color(0xff175ab6);
const muted = Color(0xff52636b);
const canvas = Color(0xfff0f5fc);
const codeFont = 'IBM Plex Mono';
const codeLanguages = ['Python', 'C++', 'Java', 'C#', 'Dart'];
const stroke = Color(0xffd4e0ef);
const warning = Color(0xffb72439);
const headerGradient = LinearGradient(
  colors: [Color(0xff142b66), Color(0xff1b61b6), Color(0xff007f83)],
);

Color marksColor(double fraction) => switch (fraction) {
  >= .9 => const Color(0xff087443),
  >= .8 => const Color(0xff4a731d),
  >= .7 => const Color(0xff806500),
  >= .6 => const Color(0xff955800),
  >= .5 => const Color(0xffa44714),
  _ => const Color(0xffbd283a),
};
