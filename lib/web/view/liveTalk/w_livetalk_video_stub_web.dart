/// `liveTalkVideoView`의 비-웹 스텁(VM 테스트·모바일 컴파일용). 실제 구현은
/// `w_livetalk_video_html_web.dart`.
import 'package:flutter/material.dart';

Widget liveTalkVideoView({
  required String url,
  double radius = 0,
  String fit = 'contain',
  String background = '#000',
  bool controls = false,
}) =>
    const SizedBox.expand();
