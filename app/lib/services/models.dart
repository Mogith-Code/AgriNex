import 'dart:typed_data';
import 'account.dart';
enum Role { farmer, officer }

/// Text for a sensor value. A missing value (NaN) is shown as a dash, never as a number.
String show(double v, {int digits = 0, String unit = ''}) => v.isNaN ? '–' : '${v.toStringAsFixed(digits)}$unit';

/// One pump run.
class PumpRun {
  const PumpRun(this.start, this.length, this.litres, {this.manual = false});
  final DateTime start;
  final Duration length;
  final double litres;
  final bool manual;
}

/// One hour of `/devices/{id}/history`. Missing values are NaN.
class HourSummary {
  const HourSummary(this.time, {this.moisture = double.nan, this.ph = double.nan, this.soilTemp = double.nan, this.airTemp = double.nan, this.humidity = double.nan, this.litres = 0, this.runs = const []});
  final DateTime time;
  final double moisture, ph, soilTemp, airTemp, humidity, litres;
  final List<PumpRun> runs;
}

/// What happened to a command.
enum CommandResult {
  done,

  /// The device got it but did not start the pump (rest time or sensor fault).
  refused,

  /// No answer from the device or no internet.
  noAnswer,
}

/// One live reading from the field device. Field names match `/devices/{id}/live`.
/// A sensor without a reading is NaN.
class Reading {
  const Reading({required this.moisture, required this.ph, required this.soilTemp, required this.airTemp, required this.humidity, this.pump = false, this.mode = 'auto', this.litresToday = 0, this.pumpRuns = 0, this.fault = false, this.target = (40, 60)});
  final double moisture, ph, soilTemp, airTemp, humidity, litresToday;
  final bool pump, fault;
  final String mode;
  final int pumpRuns;
  final (int, int) target;

  Reading copyWith({double? moisture, bool? pump, String? mode, double? litresToday, int? pumpRuns, bool? fault, (int, int)? target}) => Reading(
        moisture: moisture ?? this.moisture, ph: ph, soilTemp: soilTemp, airTemp: airTemp, humidity: humidity,
        pump: pump ?? this.pump, mode: mode ?? this.mode, litresToday: litresToday ?? this.litresToday, pumpRuns: pumpRuns ?? this.pumpRuns, fault: fault ?? this.fault, target: target ?? this.target);
}

/// No sensor has a value.
const noReading = Reading(moisture: double.nan, ph: double.nan, soilTemp: double.nan, airTemp: double.nan, humidity: double.nan);

class SoilReport {
  const SoilReport({this.n = 18, this.p = 24, this.k = 110, this.ph = 6.4, this.ec = 0.8, this.date = '19 Oct 2026', this.lab = 'HORDI'});
  final double n, p, k, ph, ec;
  final String date, lab;
}

class CropResult {
  const CropResult(this.name, this.score, this.image, this.reasons);
  final String name;

  /// Null when there is no photo of this crop.
  final String? image;
  final int score;
  final List<String> reasons;
}

/// One season of a rotation plan (F38).
class PlanSeason {
  const PlanSeason(this.season, this.crop, this.reason, {required this.target});
  final String season, crop, reason;

  /// Soil moisture this crop likes.
  final (int, int) target;
}

class CropAdvice {
  const CropAdvice({required this.crops, required this.avoid, required this.avoidReason, required this.source, this.plan = const []});
  final List<PlanSeason> plan;
  final List<CropResult> crops;
  final List<String> avoid;
  final String avoidReason;

  /// `trained`, `rules` or `demo`.
  final String source;
}

class CropDetail {
  const CropDetail({required this.days, required this.water, required this.returns, required this.helps, required this.fertilizer, required this.tips, this.watch = const []});
  final String days, water, returns, tips;

  /// What does not fit well.
  final List<String> helps, watch;
  final List<(String, String, String)> fertilizer;
}

class LeafResult {
  const LeafResult(this.name, this.confidence, {this.second = '', this.secondConfidence = 0, this.fungal = false, required this.source});

  /// A real photo while there is no trained model: nothing is guessed.
  static const notChecked = LeafResult('', 0, source: 'demo');
  final String name, second, source;
  final int confidence, secondConfidence;
  final bool fungal;
  bool get checked => name.isNotEmpty;
  bool get healthy => name == 'Healthy leaf';

  /// Below 60 % the app says "We're not sure" and offers an expert.
  bool get sure => confidence >= 60;
  String get screen => !sure ? 'F52' : healthy ? 'F51' : 'F50';
}

class ExpertAnswer {
  const ExpertAnswer(this.disease, this.advice, this.at);
  final String disease, advice;
  final DateTime at;
}

/// A photo that was sent to the expert team.
class ExpertCase {
  const ExpertCase({required this.id, required this.sentAt, required this.result, this.answer});
  final String id;
  final DateTime sentAt;
  final LeafResult result;
  final ExpertAnswer? answer;
}

class Scan {
  const Scan(this.name, this.when, this.status, this.image, this.screen, {this.bytes, this.result, this.expert});
  final String name, when, status, image, screen;

  /// The farmer's own photo. Sample scans have only [image].
  final Uint8List? bytes;
  final LeafResult? result;
  final ExpertCase? expert;
}

class PaymentResult {
  const PaymentResult(this.ok, {this.payment, this.reason = '', this.unsure = false});
  final bool ok;

  /// The payment as the server wrote it. Null with the dummy checkout.
  final Payment? payment;

  /// Why it failed.
  final String reason;

  /// True when the bank may still take the money.
  final bool unsure;
}

class Plan {
  const Plan(this.name, this.price, this.short, this.long, this.features);
  final String name, short, long;
  final int price;
  final List<(String, bool)> features;

  /// Yearly plan = 12 months for the price of 10.
  int amount({required bool yearly}) => yearly ? price * 10 : price;
}

class Officer {
  const Officer(this.name, this.area, this.next, this.photo, this.rating, this.reviews, {this.fee = 1500});
  final String name, area, next, photo, rating;
  final int reviews, fee;
}

class FarmerRequest {
  const FarmerRequest(this.name, this.area, this.size, this.date, this.field, this.time);
  final String name, area, size, date, field, time;
}

class SentReport {
  const SentReport(this.name, this.field, this.date, this.npk);
  final String name, field, date, npk;
}

/// LKR 100 goes to AgriNex; the officer keeps the visit fee.
const bookingFee = 100;

String money(num n) {
  final s = n.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return 'LKR $b';
}
