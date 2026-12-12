
import 'package:com.snowlive/mobile/view/login/v_email_signup.dart';
import 'package:com.snowlive/mobile/viewmodel/auth/vm_login.dart';
import 'package:com.snowlive/mobile/view/onboarding/v_tos.dart';
import 'package:com.snowlive/mobile/viewmodel/auth/vm_tos.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:com.snowlive/core/widget/w_fullScreenDialog.dart';
import 'package:flutter_svg/flutter_svg.dart';

class EmailLoginPage extends StatefulWidget {
  const EmailLoginPage({Key? key}) : super(key: key);

  @override
  State<EmailLoginPage> createState() => _EmailLoginPageState();
}

class _EmailLoginPageState extends State<EmailLoginPage> {

  TextEditingController _textEditingController = TextEditingController();
  TextEditingController _textEditingController2 = TextEditingController();
  final _formKey = GlobalKey<FormState>();


  @override
  Widget build(BuildContext context) {
    Get.put(TermsOfServiceViewModel());

    final double _statusBarSize = MediaQuery.of(context).padding.top;
    Size _size = MediaQuery.of(context).size;

    return WillPopScope(
      onWillPop: () {
        return Future(() => false);
      }, //안드에서 뒤로가기누르면 앱이 꺼지는걸 막는 기능 Willpopscope
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Stack(
          children: [
            Scaffold(backgroundColor: Colors.white,
              resizeToAvoidBottomInset: true,
              extendBodyBehindAppBar: true,
              appBar: PreferredSize(
                preferredSize: Size.fromHeight(58),
                child: AppBar(
                  leading: Padding(
          padding: EdgeInsets.only(left: 8),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: SvgPicture.asset('assets/imgs/icons/icon_snowLive_back.svg', width: 26, height: 26),
            highlightColor: Colors.transparent,
          ),
        ),
                  backgroundColor: Colors.white,
                  elevation: 0.0,
                  centerTitle: false,
                  titleSpacing: 0,
                  title: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Text(
                      '',
                      style: TextStyle(
                          color: Color(0xFF111111),
                          fontWeight: FontWeight.bold,
                          fontSize: 23),
                    ),
                  ),
                ),
              ),
              body: SingleChildScrollView(
                child: Padding(
                  padding:
                  EdgeInsets.only(top: _statusBarSize+58, left: 16, right: 16, bottom: _statusBarSize + 80),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '이메일을 이용하여\n로그인을 진행합니다.',
                            style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                height: 1.3),
                          ),
                          SizedBox(
                            height: 8,
                          ),
                          Text(
                            '이전에 가입하신 이메일로 로그인 해주세요.\n회원이 아니시라면 회원가입을 진행해주세요.',
                            style: TextStyle(
                                color: Color(0xff949494),
                                fontSize: 13,
                                height: 1.5
                            ),
                          ),
                          SizedBox(
                            height: 30,
                          ),
                          Form(
                            key: _formKey,
                            child: Column(
                              children: [
                                Container(
                                  child: Center(
                                    child: TextFormField(
                                      textAlignVertical: TextAlignVertical.center,
                                      cursorColor: Color(0xff377EEA),
                                      cursorHeight: 16,
                                      cursorWidth: 2,
                                      autovalidateMode: AutovalidateMode.onUserInteraction,
                                      controller: _textEditingController,
                                      strutStyle: StrutStyle(leading: 0.3),
                                      decoration: InputDecoration(
                                          floatingLabelBehavior: FloatingLabelBehavior.never,
                                          errorStyle: TextStyle(
                                            fontSize: 12,
                                          ),
                                          labelStyle: TextStyle(color: Color(0xff949494), fontSize: 15),
                                          hintStyle: TextStyle(color: Color(0xffb7b7b7), fontSize: 15),
                                          hintText: '이메일 주소 입력',
                                          labelText: '이메일',
                                          contentPadding: EdgeInsets.only(
                                              top: 20, bottom: 16, left: 16, right: 16),
                                          fillColor: Color(0xFFEFEFEF),
                                          hoverColor: Colors.transparent,
                                          filled: true,
                                          focusColor: Colors.transparent,
                                          border: OutlineInputBorder(
                                            borderSide: BorderSide(color: Color(0xFFEFEFEF)),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          errorBorder: OutlineInputBorder(
                                            borderSide: BorderSide(color: Colors.transparent),
                                          ),
                                          focusedBorder:  OutlineInputBorder(
                                            borderSide: BorderSide(color: Colors.transparent),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderSide: BorderSide(color: Colors.transparent),
                                            borderRadius: BorderRadius.circular(6),
                                          )),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 20,
                                ),
                                Container(
                                  child: Center(
                                    child: TextFormField(
                                      obscureText: true,
                                      textAlignVertical: TextAlignVertical.center,
                                      cursorColor: Color(0xff377EEA),
                                      cursorHeight: 16,
                                      cursorWidth: 2,
                                      autovalidateMode: AutovalidateMode.onUserInteraction,
                                      controller: _textEditingController2,
                                      strutStyle: StrutStyle(leading: 0.3),
                                      decoration: InputDecoration(
                                          floatingLabelBehavior: FloatingLabelBehavior.never,
                                          errorStyle: TextStyle(
                                            fontSize: 12,
                                          ),
                                          labelStyle: TextStyle(color: Color(0xff949494), fontSize: 15),
                                          hintStyle: TextStyle(color: Color(0xffb7b7b7), fontSize: 15),
                                          hintText: '비밀번호 입력',
                                          labelText: '비밀번호',
                                          contentPadding: EdgeInsets.only(
                                              top: 20, bottom: 16, left: 16, right: 16),
                                          fillColor: Color(0xFFEFEFEF),
                                          hoverColor: Colors.transparent,
                                          filled: true,
                                          focusColor: Colors.transparent,
                                          border: OutlineInputBorder(
                                            borderSide: BorderSide(color: Color(0xFFEFEFEF)),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          errorBorder:  OutlineInputBorder(
                                            borderSide: BorderSide(color: Colors.transparent),
                                          ),
                                          focusedBorder:  OutlineInputBorder(
                                            borderSide: BorderSide(color: Colors.transparent),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderSide: BorderSide(color: Colors.transparent),
                                            borderRadius: BorderRadius.circular(6),
                                          )),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              right: 0,
              left: 0,
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(left: 16, right: 16, bottom: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {_textEditingController.clear();
                          _textEditingController2.clear();
                          Get.to(()=>EmailSignupPage());
                          },
                          child: Text(
                            '새 이메일로 가입',
                            style: TextStyle(color: Color(0xff3D83ED), fontSize: 16, fontWeight: FontWeight.bold),

                          ),
                          style: TextButton.styleFrom(
                              elevation: 0,
                              splashFactory: InkRipple.splashFactory,
                              minimumSize: Size(100, 56),
                              backgroundColor: Color(0xFFD8E7FD)),
                        ),
                      ),
                      SizedBox(
                        width: 8,
                      ),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            final _id = _textEditingController.text.trim();
                            final _pw = _textEditingController2.text;
                            CustomFullScreenDialog.showDialog();
                            try{
                              // 1) 테스트 로그인(아이디/비번) 우선 시도 — 어드민 앱 설정의
                              //    테스트 ID/PW와 일치하면 고정 테스트 유저로 로그인(홈 이동).
                              final _loginVM = Get.find<LoginViewModel>();
                              final _testOk = await _loginVM.signInWithTestId(_id, _pw);
                              if (_testOk) {
                                CustomFullScreenDialog.cancelDialog();
                                return; // findUserAPI가 홈으로 이동시킴
                              }
                              // 2) 일반 이메일 로그인(기존 동작)
                              final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
                                  email: _id, password: _pw);
                              CustomFullScreenDialog.cancelDialog();
                              if(credential.user != null){
                                Get.offAll(()=>TermsOfServiceView());
                              }
                            }catch(e){
                              CustomFullScreenDialog.cancelDialog();
                              Get.snackbar('로그인 실패', '로그인 정보를 확인해 주세요.',
                                  margin: EdgeInsets.only(right: 20, left: 20, bottom: 12),
                                  snackPosition: SnackPosition.BOTTOM,
                                  backgroundColor: Colors.black87,
                                  colorText: Colors.white,
                                  duration: Duration(milliseconds: 3000));
                            }
                          },
                          child: Text(
                            '로그인하기',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16),
                          ),
                          style: TextButton.styleFrom(
                              shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(6))),
                              elevation: 0,
                              splashFactory: InkRipple.splashFactory,
                              minimumSize: Size(100, 56),
                              backgroundColor: _formKey.isBlank == null
                                  ? Color(0xffDEDEDE)
                                  : Color(0xff377EEA)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}