import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../data/catalog.dart';
import '../controllers/app_controller.dart';
import '../theme/app_theme.dart';

/// Search field shared by Home and Shop. The query lives in AppController
/// so both tabs stay in sync; the field mirrors it both ways.
class AppSearchField extends StatefulWidget {
  final AppController controller;
  final String hint;
  final bool light;
  const AppSearchField({
    super.key,
    required this.controller,
    this.hint = 'Search oils, combos, pallilu, karampodi…',
    this.light = false,
  });

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late Worker _worker;

  @override
  void initState() {
    super.initState();
    _text.text = widget.controller.searchQuery.value;
    _focus.addListener(_onFocus);
    _worker = ever<String>(widget.controller.searchQuery, (q) {
      if (q != _text.text) {
        _text.value = TextEditingValue(
            text: q, selection: TextSelection.collapsed(offset: q.length));
      }
    });
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _worker.dispose();
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: motionOf(context, AppMotion.quick),
      curve: AppMotion.curve,
      height: 54,
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: focused ? AppColors.blue : AppColors.hairlineStrong,
          width: focused ? 1.6 : 1,
        ),
        boxShadow: focused ? AppShadows.card : null,
      ),
      child: Row(
        children: [
          const SizedBox(width: AppSpace.md),
          Icon(Icons.search_rounded,
              color: focused ? AppColors.blue : AppColors.textSecondary,
              size: 22),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: TextField(
              controller: _text,
              focusNode: _focus,
              onChanged: (v) => widget.controller.searchQuery.value = v,
              textInputAction: TextInputAction.search,
              style: AppText.body.copyWith(fontSize: 15),
              decoration: InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                hintText: widget.controller.tr('search_hint'),
                hintStyle: AppText.body.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _text,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox(width: AppSpace.md);
              return IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _text.clear();
                  widget.controller.searchQuery.value = '';
                },
                icon: const Icon(Icons.close_rounded,
                    size: 20, color: AppColors.textSecondary),
              );
            },
          ),
        ],
      ),
    );
  }
}

const categoryIcons = <String, IconData>{
  'All': Icons.apps_rounded,
  'Oils': Icons.water_drop_outlined,
  'Combos': Icons.inventory_2_outlined,
  'Pallilu': Icons.grain_rounded,
  'Karampodi': Icons.local_fire_department_outlined,
  'Powders': Icons.blender_outlined,
  'Flours': Icons.bakery_dining_outlined,
  'Grains': Icons.grass_rounded,
  'Rice': Icons.rice_bowl_outlined,
};

/// Horizontal pill rail used on Home. Animated selection, 48dp targets.
class CategoryRail extends StatelessWidget {
  final AppController controller;
  const CategoryRail({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: Obx(() {
        final selectedCat = controller.category.value;
        return ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
          itemCount: kCategories.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpace.sm),
          itemBuilder: (context, i) =>
              _chip(context, kCategories[i], kCategories[i] == selectedCat),
        );
      }),
    );
  }

  Widget _chip(BuildContext context, String cat, bool selected) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Category $cat',
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          controller.category.value = cat;
        },
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: motionOf(context, AppMotion.standard),
          curve: AppMotion.curve,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : const Color(0xFFE8F5E9),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: const Color(0xFF2E7D32), width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(categoryIcons[cat] ?? Icons.eco_outlined,
                  size: 19,
                  color: selected ? Colors.white : AppColors.blueDark),
              const SizedBox(width: 6),
              Text(controller.tr(cat.toLowerCase()),
                  style: AppText.label.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : AppColors.ink)),
            ],
          ),
        ),
      ),
    );
  }
}
