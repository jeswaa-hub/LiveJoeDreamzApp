import 'package:dio/dio.dart';
import 'package:dream_community_app/core/api/dio_client.dart';
import 'package:dream_community_app/core/api/api_endpoints.dart';
import 'package:dream_community_app/core/models/admin_dashboard_model.dart';

class AdminService {
  final Dio _dio = DioClient().dio;

  /// Fetch Executive KPI Dashboard Stats
  Future<AdminDashboardModel?> getDashboardStats() async {
    try {
      final response = await _dio.get(ApiEndpoints.adminDashboardStats);
      if (response.statusCode == 200 && response.data != null) {
        return AdminDashboardModel.fromJson(response.data as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Fetch user list with pagination (10 per page), search, and role filter
  Future<Map<String, dynamic>?> getUsers({
    String? search,
    String? role,
    int page = 1,
    int perPage = 10,
    bool staffOnly = false,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'page': page,
        'per_page': perPage,
        if (staffOnly) 'staff_only': 1,
      };
      if (search != null && search.trim().isNotEmpty) {
        queryParams['search'] = search.trim();
      }
      if (role != null && role.isNotEmpty && role != 'all') {
        queryParams['role'] = role;
      }

      final response = await _dio.get(
        ApiEndpoints.adminUsers,
        queryParameters: queryParams,
      );

      if (response.statusCode == 200 && response.data != null) {
        return response.data as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Update a user's role & optional custom AdminRole assignment (Super Admin only)
  Future<Map<String, dynamic>> updateUserRole({
    required dynamic userId,
    required String role,
    int? adminRoleId,
    bool includeAdminRoleId = false,
  }) async {
    try {
      final response = await _dio.put(
        ApiEndpoints.adminUpdateUserRole(userId),
        data: {
          'role': role,
          if (includeAdminRoleId) 'admin_role_id': adminRoleId,
        },
      );
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': response.data['message'] ?? 'Role updated successfully.',
        };
      }
      return {
        'success': false,
        'message': response.data?['message'] ?? 'Failed to update role.',
      };
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? 'Failed to update user role.';
      return {
        'success': false,
        'message': msg,
      };
    } catch (e) {
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Fetch custom AdminRoles and permission groups (Super Admin only)
  Future<Map<String, dynamic>?> getRoles() async {
    try {
      final response = await _dio.get(ApiEndpoints.adminRoles);
      if (response.statusCode == 200 && response.data != null) {
        final rawRoles = (response.data['roles'] as List? ?? []);
        final roles = rawRoles
            .map((e) => AdminRoleModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();

        final rawGroups = response.data['permission_groups'] as Map? ?? {};
        final groups = rawGroups.entries.map((entry) {
          final itemsMap = Map<String, String>.from(
            (entry.value as Map).map((k, v) => MapEntry(k.toString(), v.toString())),
          );
          return PermissionGroupModel(title: entry.key.toString(), items: itemsMap);
        }).toList();

        return {'roles': roles, 'permissionGroups': groups};
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> saveRole({
    int? id,
    required String name,
    String? description,
    required Map<String, bool> permissions,
  }) async {
    try {
      final payload = {
        'name': name.trim(),
        if (description != null) 'description': description.trim(),
        'permissions': permissions,
      };
      final response = id == null
          ? await _dio.post(ApiEndpoints.adminRoles, data: payload)
          : await _dio.put(ApiEndpoints.adminRole(id), data: payload);

      return {
        'success': response.statusCode == 200 || response.statusCode == 201,
        'message': response.data?['message'] ?? 'Role saved.',
      };
    } on DioException catch (e) {
      String msg = e.response?.data?['message'] ?? 'Failed to save role.';
      final errors = e.response?.data?['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) msg = first.first.toString();
      }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<Map<String, dynamic>> deleteRole(int id) async {
    try {
      final response = await _dio.delete(ApiEndpoints.adminRole(id));
      return {
        'success': response.statusCode == 200,
        'message': response.data?['message'] ?? 'Role deleted.',
      };
    } on DioException catch (e) {
      return {
        'success': false,
        'message': e.response?.data?['message'] ?? 'Failed to delete role.',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }
}

