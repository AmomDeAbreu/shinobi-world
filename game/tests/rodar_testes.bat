@echo off
rem Roda os testes no Windows. Uso: tests\rodar_testes.bat C:\caminho\Godot_v4.3-stable_win64_console.exe
set GODOT=%1
if "%GODOT%"=="" set GODOT=godot
cd /d "%~dp0\.."
%GODOT% --headless --path . res://tests/test_m1.tscn
%GODOT% --headless --path . res://tests/test_kit.tscn
%GODOT% --headless --path . res://tests/test_duel.tscn
%GODOT% --headless --path . res://tests/test_academy.tscn
%GODOT% --headless --path . res://tests/test_process.tscn -- --save=user://teste_processo.json --phase=jogar
%GODOT% --headless --path . res://tests/test_process.tscn -- --save=user://teste_processo.json --phase=conferir
%GODOT% --headless --path . res://tests/test_process.tscn -- --save=user://teste_processo_genin.json --phase=genin
%GODOT% --headless --path . res://tests/test_process.tscn -- --save=user://teste_processo_genin.json --phase=conferir_genin
pause
