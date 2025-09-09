//
//  BookSummaryRow.swift
//  SampleApp
//
//  Created by 박민서 on 9/9/25.
//

import CoreDomain
import SwiftUI

struct BookSummaryRow: View {
    let book: BookSummary

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.secondarySystemFill))
                .frame(width: 52, height: 72)
                .overlay {
                    Image(systemName: "book.closed")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

            VStack(alignment: .leading, spacing: 6) {
                Text(book.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)

                Text(book.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)

                Text(book.priceText)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.blue)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }
}
