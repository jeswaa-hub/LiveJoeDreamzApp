import 'package:flutter/material.dart';
import 'package:dream_community_app/core/models/time_tracking_model.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';
import 'package:dream_community_app/features/admin/services/time_tracking_service.dart';
import 'package:dream_community_app/features/admin/widgets/simple_color_picker.dart';
import 'package:dream_community_app/shared/widgets/app_toast.dart';

class ManageProjectsModal extends StatefulWidget {
  final VoidCallback onChanged;

  const ManageProjectsModal({super.key, required this.onChanged});

  static Future<void> show(BuildContext context, {required VoidCallback onChanged}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ManageProjectsModal(onChanged: onChanged),
    );
  }

  @override
  State<ManageProjectsModal> createState() => _ManageProjectsModalState();
}

class _ManageProjectsModalState extends State<ManageProjectsModal> {
  static const _colorPresets = ['#00dbe9', '#38bdf8', '#60a5fa', '#e2e8f0', '#f59e0b'];

  final TimeTrackingService _service = TimeTrackingService();
  final TextEditingController _nameController = TextEditingController();

  List<TimeTrackingProjectModel> _projects = [];
  bool _isLoading = true;
  bool _isMutating = false;

  // Null = list mode; 'create' = create form; 'edit' = editing _editingProject
  String? _formMode;
  TimeTrackingProjectModel? _editingProject;
  String _selectedColor = '#00dbe9';
  bool _editIsActive = true;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadProjects() async {
    setState(() => _isLoading = true);
    final items = await _service.getManageProjects();
    if (!mounted) return;
    setState(() {
      _projects = items;
      _isLoading = false;
    });
  }

  void _openCreateForm() {
    FocusScope.of(context).unfocus();
    _nameController.clear();
    setState(() {
      _formMode = 'create';
      _editingProject = null;
      _selectedColor = '#00dbe9';
      _editIsActive = true;
    });
  }

  void _openEditForm(TimeTrackingProjectModel project) {
    FocusScope.of(context).unfocus();
    _nameController.text = project.name;
    setState(() {
      _formMode = 'edit';
      _editingProject = project;
      _selectedColor = project.color;
      _editIsActive = project.isActive;
    });
  }

  void _closeForm() {
    FocusScope.of(context).unfocus();
    setState(() {
      _formMode = null;
      _editingProject = null;
    });
  }

  Future<void> _submitForm() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      AppToast.show(context, 'Please enter a project name.', type: ToastType.error);
      return;
    }

    setState(() => _isMutating = true);
    Map<String, dynamic> res;
    if (_formMode == 'edit' && _editingProject != null) {
      res = await _service.updateProject(
        id: _editingProject!.id,
        name: name,
        color: _selectedColor,
        isActive: _editIsActive,
      );
    } else {
      res = await _service.createProject(name: name, color: _selectedColor);
    }

    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Saved!', type: ToastType.success);
      _closeForm();
      await _loadProjects();
      widget.onChanged();
    } else {
      AppToast.show(context, res['message'] ?? 'Could not save project.', type: ToastType.error);
    }
  }

  Future<void> _toggleActive(TimeTrackingProjectModel project) async {
    if (_isMutating) return;
    setState(() => _isMutating = true);
    final res = await _service.updateProject(id: project.id, isActive: !project.isActive);
    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      AppToast.show(
        context,
        '${project.name} ${!project.isActive ? "activated" : "paused"}.',
        type: ToastType.info,
      );
      await _loadProjects();
      widget.onChanged();
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to update status.', type: ToastType.error);
    }
  }

  Future<void> _confirmDelete(TimeTrackingProjectModel project) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0A1929),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Delete Project?', style: AppColors.soraBold(15).copyWith(color: Colors.white)),
        content: Text(
          'Delete "${project.name}"? Existing staff assignments to this project will be cleared.',
          style: AppColors.geistRegular(12).copyWith(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: AppColors.geistMedium(12).copyWith(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    setState(() => _isMutating = true);
    final res = await _service.deleteProject(project.id);
    if (!mounted) return;
    setState(() => _isMutating = false);

    if (res['success'] == true) {
      AppToast.show(context, res['message'] ?? 'Project deleted.', type: ToastType.success);
      await _loadProjects();
      widget.onChanged();
    } else {
      AppToast.show(context, res['message'] ?? 'Failed to delete project.', type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxH = MediaQuery.of(context).size.height * 0.88;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: const BoxDecoration(
          color: Color(0xFF08121E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _formMode != null ? Icons.edit_note_rounded : Icons.folder_copy_rounded,
                        color: AppColors.cyan,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _formMode == 'edit'
                            ? 'EDIT PROJECT'
                            : _formMode == 'create'
                                ? 'NEW PROJECT CATEGORY'
                                : 'MANAGE PROJECTS',
                        style: AppColors.soraBold(15).copyWith(color: Colors.white, letterSpacing: 0.5),
                      ),
                    ),
                    if (_formMode == null)
                      GestureDetector(
                        onTap: _openCreateForm,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.cyan,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.add_rounded, size: 15, color: Color(0xFF040A12)),
                              const SizedBox(width: 3),
                              Text('New', style: AppColors.soraBold(11).copyWith(color: const Color(0xFF040A12))),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white60),
                      onPressed: () => _formMode != null ? _closeForm() : Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(color: Color(0x14FFFFFF), height: 1),
              Flexible(
                child: _formMode != null ? _buildForm() : _buildProjectsList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PROJECT NAME',
            style: AppColors.geistBold(10).copyWith(color: AppColors.cyan, letterSpacing: 1.2),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF040A12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: TextField(
              controller: _nameController,
              autofocus: true,
              style: AppColors.geistMedium(13).copyWith(color: Colors.white),
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                hintText: 'e.g. Video Production, Admin Ops',
                hintStyle: AppColors.geistRegular(12).copyWith(color: Colors.white30),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SimpleColorPicker(
            key: ValueKey('${_formMode}_${_editingProject?.id ?? 'new'}'),
            initialHex: _selectedColor,
            presets: _colorPresets,
            onColorChanged: (hex) => _selectedColor = hex,
          ),
          if (_formMode == 'edit') ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1929),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Project Active', style: AppColors.soraBold(13).copyWith(color: Colors.white)),
                        Text(
                          _editIsActive ? 'Available for staff clock-in' : 'Paused (hidden from clock-in)',
                          style: AppColors.geistRegular(11).copyWith(color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _editIsActive,
                    activeTrackColor: AppColors.cyan,
                    onChanged: (v) => setState(() => _editIsActive = v),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                flex: 1,
                child: GestureDetector(
                  onTap: _isMutating ? null : _closeForm,
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A1929),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    alignment: Alignment.center,
                    child: Text('Back', style: AppColors.geistBold(12).copyWith(color: Colors.white70)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: GestureDetector(
                  onTap: _isMutating ? null : _submitForm,
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: _isMutating ? AppColors.cyan.withValues(alpha: 0.5) : AppColors.cyan,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: _isMutating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF040A12)),
                          )
                        : Text(
                            _formMode == 'edit' ? 'SAVE CHANGES' : 'CREATE PROJECT',
                            style: AppColors.soraBold(12).copyWith(
                              color: const Color(0xFF040A12),
                              letterSpacing: 0.8,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProjectsList() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 42),
        child: Center(child: CircularProgressIndicator(color: AppColors.cyan, strokeWidth: 2.5)),
      );
    }

    if (_projects.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Center(
          child: Text('No project categories yet.', style: AppColors.geistRegular(12).copyWith(color: Colors.white54)),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
      itemCount: _projects.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final p = _projects[idx];
        final projColor = TimeTrackingProjectModel.parseColor(p.color);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF0A1929),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: p.isActive ? projColor.withValues(alpha: 0.32) : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: p.isActive ? projColor : Colors.white24,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            p.name,
                            style: AppColors.soraBold(13).copyWith(
                              color: p.isActive ? Colors.white : Colors.white54,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (p.isActive ? const Color(0xFF22C55E) : Colors.white38)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            p.isActive ? 'ACTIVE' : 'PAUSED',
                            style: AppColors.geistBold(8).copyWith(
                              color: p.isActive ? const Color(0xFF22C55E) : Colors.white54,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${p.logsCount} shift${p.logsCount == 1 ? '' : 's'}',
                      style: AppColors.geistRegular(10).copyWith(color: Colors.white54),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: p.isActive ? 'Pause' : 'Activate',
                icon: Icon(
                  p.isActive ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                  color: p.isActive ? const Color(0xFFF59E0B) : const Color(0xFF22C55E),
                  size: 20,
                ),
                onPressed: _isMutating ? null : () => _toggleActive(p),
              ),
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined, color: AppColors.cyan, size: 19),
                onPressed: _isMutating ? null : () => _openEditForm(p),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 19),
                onPressed: _isMutating ? null : () => _confirmDelete(p),
              ),
            ],
          ),
        );
      },
    );
  }
}

