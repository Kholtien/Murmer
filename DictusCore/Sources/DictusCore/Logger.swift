// DictusCore/Sources/DictusCore/Logger.swift
import os.log

/// Centralized loggers for Dictus subsystems.
/// Usage: DictusLogger.keyboard.debug("message")
@available(iOS 14.0, macOS 11.0, *)
public enum DictusLogger {
    public static let app = Logger(subsystem: "au.milliard.murmer", category: "app")
    public static let keyboard = Logger(subsystem: "au.milliard.murmer", category: "keyboard")
    public static let appGroup = Logger(subsystem: "au.milliard.murmer", category: "appGroup")
}
