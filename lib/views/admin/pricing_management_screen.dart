import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/localization/app_strings.dart';
import '../../data/models/service_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../../view_models/admin_viewmodel.dart';
import '../shared/public_layout.dart';

class PricingManagementScreen extends StatelessWidget {
  const PricingManagementScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (context) =>
            AdminViewModel(context.read<SalonRepository>())..load(),
        child: const _PricingManagementBody(),
      );
}

class _PricingManagementBody extends StatelessWidget {
  const _PricingManagementBody();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PublicLayout(
      admin: true,
      currentRoute: '/admin/pricing',
      showFooter: false,
      child: Consumer<AdminViewModel>(builder: (context, model, _) {
        if (model.isLoading && model.services.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (model.error != null && model.services.isEmpty) {
          return Center(child: Text(strings.t('errorGeneric')));
        }
        final wide = MediaQuery.sizeOf(context).width > 760;
        return ListView(children: [
          SiteContent(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(strings.t('adminEyebrow'),
                    style: const TextStyle(
                        color: AppColors.brand,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        letterSpacing: 1.3)),
                const SizedBox(height: 12),
                LayoutBuilder(builder: (context, constraints) {
                  final compact = constraints.maxWidth < 560;
                  final heading = SectionHeading(
                      title: strings.t('adminTitle'),
                      body: strings.t('adminBody'));
                  final addButton = FilledButton.icon(
                    onPressed: () => _edit(context, model),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(strings.t('addService')),
                  );
                  return compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            heading,
                            const SizedBox(height: 12),
                            addButton
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: heading),
                            const SizedBox(width: 12),
                            addButton,
                          ],
                        );
                }),
                const SizedBox(height: 24),
                if (wide)
                  _DesktopServiceTable(
                    model: model,
                    onEdit: (service) => _edit(context, model, service),
                    onDelete: (service) => _delete(context, model, service),
                  )
                else
                  ...model.services.map((service) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _MobileServiceCard(
                          service: service,
                          onEdit: () => _edit(context, model, service),
                          onDelete: () => _delete(context, model, service),
                          onToggle: () => model.toggle(service),
                        ),
                      )),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      color: AppColors.soft,
                      borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    const Icon(Icons.publish_outlined, color: AppColors.brand),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(strings.t('publishPrice'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text(strings.t('savedPrice'),
                              style: const TextStyle(
                                  color: AppColors.muted, fontSize: 13)),
                        ])),
                    TextButton.icon(
                      onPressed: () => model.load(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(strings.t('saveChanges')),
                    ),
                  ]),
                ),
              ])),
        ]);
      }),
    );
  }

  Future<void> _edit(BuildContext context, AdminViewModel model,
      [ServiceModel? service]) async {
    final strings = AppStrings.of(context);
    final key = GlobalKey<FormState>();
    var name = service?.name ?? '';
    var description = service?.description ?? '';
    var category = service?.category ?? 'Cắt';
    var duration = service?.durationMinutes.toString() ?? '';
    var price = service?.price.toString() ?? '';
    const categories = ['Cắt', 'Uốn', 'Nhuộm', 'Gội & chăm sóc', 'Combo'];
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.t(service == null ? 'addService' : 'edit')),
        content: SizedBox(
          width: 560,
          child: Form(
            key: key,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                initialValue: name,
                decoration:
                    InputDecoration(labelText: strings.t('serviceName')),
                validator: (value) => value == null || value.trim().isEmpty
                    ? strings.t('required')
                    : null,
                onChanged: (value) => name = value,
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: description,
                decoration:
                    InputDecoration(labelText: strings.t('description')),
                maxLines: 2,
                onChanged: (value) => description = value,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: InputDecoration(labelText: strings.t('category')),
                items: categories
                    .map((value) =>
                        DropdownMenuItem(value: value, child: Text(value)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) category = value;
                },
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: TextFormField(
                  initialValue: duration,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: strings.t('duration')),
                  validator: (value) {
                    final parsed = int.tryParse(value ?? '');
                    return parsed != null && parsed > 0
                        ? null
                        : strings.t('invalidDuration');
                  },
                  onChanged: (value) => duration = value,
                )),
                const SizedBox(width: 12),
                Expanded(
                    child: TextFormField(
                  initialValue: price,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: strings.t('price')),
                  validator: (value) {
                    final parsed = int.tryParse(value ?? '');
                    return parsed != null && parsed > 0
                        ? null
                        : strings.t('invalidPrice');
                  },
                  onChanged: (value) => price = value,
                )),
              ]),
            ])),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(strings.t('cancel'))),
          FilledButton(
            onPressed: () {
              if (!key.currentState!.validate()) return;
              Navigator.pop(dialogContext, true);
            },
            child: Text(strings.t('apply')),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final updated = ServiceModel(
      id: service?.id ?? 'svc-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      description: description.trim(),
      category: category,
      durationMinutes: int.parse(duration),
      price: int.parse(price),
      imageUrl: service?.imageUrl ?? '',
      isActive: service?.isActive ?? true,
    );
    await model.save(updated);
  }

  Future<void> _delete(
      BuildContext context, AdminViewModel model, ServiceModel service) async {
    final strings = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.t('deleteTitle')),
        content: Text('${service.name}\n\n${strings.t('deleteBody')}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(strings.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.t('delete')),
          ),
        ],
      ),
    );
    if (confirmed == true) await model.remove(service);
  }
}

class _DesktopServiceTable extends StatelessWidget {
  const _DesktopServiceTable(
      {required this.model, required this.onEdit, required this.onDelete});
  final AdminViewModel model;
  final ValueChanged<ServiceModel> onEdit;
  final ValueChanged<ServiceModel> onDelete;
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            Expanded(
                flex: 4,
                child: Text(strings.t('serviceName'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(
                flex: 2,
                child: Text(strings.t('category'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(
                child: Text(strings.t('duration'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(
                child: Text(strings.t('price'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(
                flex: 2,
                child: Text(strings.t('visible'),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            const SizedBox(width: 96),
          ]),
        ),
        const Divider(height: 1),
        ...model.services.map((service) => Column(children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(children: [
                  Expanded(
                      flex: 4,
                      child: Text(service.name,
                          style: const TextStyle(fontWeight: FontWeight.w600))),
                  Expanded(flex: 2, child: Text(service.category)),
                  Expanded(
                      child: Text(strings.t('durationMinutes',
                          {'minutes': service.durationMinutes}))),
                  Expanded(child: MoneyText(service.price)),
                  Expanded(
                      flex: 2,
                      child: Switch(
                          value: service.isActive,
                          onChanged: (_) => model.toggle(service))),
                  IconButton(
                      tooltip: strings.t('edit'),
                      onPressed: () => onEdit(service),
                      icon: const Icon(Icons.edit_outlined)),
                  IconButton(
                      tooltip: strings.t('delete'),
                      onPressed: () => onDelete(service),
                      icon: const Icon(Icons.delete_outline)),
                ]),
              ),
              const Divider(height: 1),
            ])),
      ]),
    );
  }
}

class _MobileServiceCard extends StatelessWidget {
  const _MobileServiceCard(
      {required this.service,
      required this.onEdit,
      required this.onDelete,
      required this.onToggle});
  final ServiceModel service;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggle;
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(service.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(
            '${service.category} · ${strings.t('durationMinutes', {
                  'minutes': service.durationMinutes
                })}',
            style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: MoneyText(service.price, emphasized: true)),
          Text(strings.t('visible')),
          Switch(value: service.isActive, onChanged: (_) => onToggle()),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              label: Text(strings.t('edit'))),
          TextButton.icon(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
              label: Text(strings.t('delete'))),
        ]),
      ]),
    );
  }
}
