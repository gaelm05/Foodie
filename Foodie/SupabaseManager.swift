//
//  SupabaseManager.swift
//  Foodie
//
//  Created by gael martinez on 12/7/26.
//
import Foundation
import Supabase

let supabase = SupabaseClient(
    supabaseURL: URL(string: Secrets.supabaseURL)!,
    supabaseKey: Secrets.supabasePublishableKey,
    options: SupabaseClientOptions(
           auth: .init(emitLocalSessionAsInitialSession: true)
       )
)
