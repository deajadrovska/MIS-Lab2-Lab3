import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/category.dart';
import '../models/meal.dart';
import '../models/meal_detail.dart';

class ApiService {
  static const String baseUrl = 'https://www.themealdb.com/api/json/v1/1';

  Future<List<Category>> getCategories() async {
    final response = await http.get(Uri.parse('$baseUrl/categories.php'));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final List categoriesJson = data['categories'];
      return categoriesJson.map((json) => Category.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load categories');
    }
  }

  Future<List<Meal>> getMealsByCategory(String category) async {
    final response = await http.get(Uri.parse('$baseUrl/filter.php?c=$category'));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final List mealsJson = data['meals'] ?? [];
      return mealsJson.map((json) => Meal.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load meals');
    }
  }

  Future<List<Meal>> searchMeals(String query) async {
    final response = await http.get(Uri.parse('$baseUrl/search.php?s=$query'));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final List? mealsJson = data['meals'];

      if (mealsJson == null) return [];

      return mealsJson.map((json) => Meal.fromJson(json)).toList();
    } else {
      throw Exception('Failed to search meals');
    }
  }

  Future<MealDetail?> getMealDetail(String id) async {
    final response = await http.get(Uri.parse('$baseUrl/lookup.php?i=$id'));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final List? mealsJson = data['meals'];

      if (mealsJson == null || mealsJson.isEmpty) return null;

      return MealDetail.fromJson(mealsJson[0]);
    } else {
      throw Exception('Failed to load meal details');
    }
  }

  Future<MealDetail?> getRandomMeal() async {
    final response = await http.get(Uri.parse('$baseUrl/random.php'));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final List? mealsJson = data['meals'];

      if (mealsJson == null || mealsJson.isEmpty) return null;

      return MealDetail.fromJson(mealsJson[0]);
    } else {
      throw Exception('Failed to load random meal');
    }
  }

  Future<List<MealDetail>> getMealsByIds(List<String> mealIds) async {
    List<MealDetail> meals = [];

    for (String id in mealIds) {
      try {
        final meal = await getMealDetail(id);
        if (meal != null) {
          meals.add(meal);
        }
      } catch (e) {
        print('Error loading meal $id: $e');
      }
    }

    return meals;
  }
}