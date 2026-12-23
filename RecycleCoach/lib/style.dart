import 'package:flutter/material.dart';

const navy = Color(0xff08248c);
const blue = Color(0xff1d79bf);
const aqua = Color(0xff10bfc0);
const ink = Color(0xff0c1819);
const pale = Color(0xfff0f2f9);
const gray = Color(0xfff0f0f0);
const line = Color(0xffdedede);
const gutter = 15.0;

Widget heading(String title, {double size = 22, TextAlign? align}) => Text(
      title,
      textAlign: align,
      style:
          TextStyle(fontSize: size, fontWeight: FontWeight.w700, height: 1.16),
    );

class Panel extends StatelessWidget {
  const Panel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(20),
      this.raised = true});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool raised;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        elevation: raised ? 1.5 : 0,
        shadowColor: const Color(0x33000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
          side: raised ? const BorderSide(color: line) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, this.onPressed, {super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 54),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            backgroundColor: navy,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            textStyle:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          child: Text(label, textAlign: TextAlign.center),
        ),
      );
}

class TextLink extends StatelessWidget {
  const TextLink(this.label, this.onPressed,
      {super.key,
      this.underline = false,
      this.color = blue,
      this.icon,
      this.alignment = Alignment.centerLeft});

  final String label;
  final VoidCallback onPressed;
  final bool underline;
  final Color color;
  final IconData? icon;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final text = Text(label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 15,
          decoration: underline ? TextDecoration.underline : null,
          decorationColor: color,
        ));
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
          alignment: alignment,
          padding: EdgeInsets.zero,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
      child: icon == null
          ? text
          : Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 5),
              Flexible(child: text),
            ]),
    );
  }
}

class ArrowRow extends StatelessWidget {
  const ArrowRow(this.label,
      {super.key,
      this.leading,
      required this.onTap,
      this.accent = false,
      this.height = 65});

  final String label;
  final Widget? leading;
  final VoidCallback onTap;
  final bool accent;
  final double height;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            child: Row(children: [
              if (leading != null) ...[leading!, const SizedBox(width: 13)],
              Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 15,
                          color: accent ? blue : ink,
                          fontWeight:
                              accent ? FontWeight.w700 : FontWeight.w400))),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_ios, size: 20),
            ]),
          ),
        ),
      );
}

class CoachHeader extends StatelessWidget {
  const CoachHeader(
      {super.key,
      this.title,
      this.back,
      this.inbox,
      this.settings,
      this.unread = false});

  final String? title;
  final VoidCallback? back;
  final VoidCallback? inbox;
  final VoidCallback? settings;
  final bool unread;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 100,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter),
          child: Row(children: [
            if (title != null)
              Expanded(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  heading('City of', size: 17),
                  const SizedBox(height: 3),
                  heading(title!, size: 25)
                ],
              ))
            else ...[
              IconButton(
                tooltip: 'Back',
                onPressed: back,
                icon: const Icon(Icons.arrow_back, size: 30),
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
              ),
              const Spacer(),
            ],
            if (inbox != null)
              IconButton(
                tooltip: 'Notifications',
                onPressed: inbox,
                icon: Stack(clipBehavior: Clip.none, children: [
                  const Icon(Icons.notifications_none, size: 30),
                  if (unread)
                    const Positioned(
                        top: 3,
                        right: 3,
                        child: CircleAvatar(
                            backgroundColor: Color(0xffff2328), radius: 4.5)),
                ]),
              ),
            if (settings != null)
              IconButton(
                  tooltip: 'Settings',
                  onPressed: settings,
                  icon: const Icon(Icons.settings_outlined, size: 34)),
          ]),
        ),
      );
}

class BlueWave extends StatelessWidget {
  const BlueWave({super.key, required this.height, this.wavy = false});

  final double height;
  final bool wavy;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: _WaveClipper(wavy),
        child: Container(
          height: height,
          decoration: const BoxDecoration(
              gradient: LinearGradient(
            colors: [Color(0x0008248c), navy],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          )),
        ),
      );
}

class _WaveClipper extends CustomClipper<Path> {
  const _WaveClipper(this.wavy);
  final bool wavy;

  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - 5)
    ..cubicTo(
        size.width * .3,
        size.height + (wavy ? 3 : 20),
        size.width * .46,
        size.height - (wavy ? 95 : 23),
        size.width,
        size.height - (wavy ? 28 : 5))
    ..lineTo(size.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant _WaveClipper oldClipper) =>
      wavy != oldClipper.wavy;
}

class CoachField extends StatelessWidget {
  const CoachField(
      {super.key,
      required this.controller,
      required this.hint,
      this.onChanged,
      this.focusNode});

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        focusNode: focusNode,
        autocorrect: false,
        onChanged: onChanged,
        textInputAction: TextInputAction.done,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xff737a7a)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 15, vertical: 17),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                  },
                ),
        ),
      );
}
