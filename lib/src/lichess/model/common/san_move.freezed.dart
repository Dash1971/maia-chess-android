// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'san_move.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SanMove {

 String get san; Move get move;



@override
bool operator ==(Object other) {
  final _this = this as SanMove;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SanMove&&(identical(other.san, _this.san) || other.san == _this.san)&&(identical(other.move, _this.move) || other.move == _this.move));
}


@override
int get hashCode {
  final _this = this as SanMove;
  return Object.hash(runtimeType,_this.san,_this.move);
}

@override
String toString() {
  final _this = this as SanMove;
  return 'SanMove(san: ${_this.san}, move: ${_this.move})';
}


}





/// @nodoc


class _SanMove extends SanMove {
  const _SanMove(this.san, this.move): super._();
  

@override final  String san;
@override final  Move move;




@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SanMove&&(identical(other.san, san) || other.san == san)&&(identical(other.move, move) || other.move == move));
}


@override
int get hashCode {
    return Object.hash(runtimeType,san,move);
}

@override
String toString() {
    return 'SanMove(san: $san, move: $move)';
}


}




// dart format on
