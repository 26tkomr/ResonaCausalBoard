import Foundation

enum CompanyMapper {
    struct Template {
        let name: String
        let affinities: [MarketKind]
    }

    static func companies(for category: NewsCategory) -> [Template] {
        mapping[category] ?? []
    }

    private static let mapping: [NewsCategory: [Template]] = [
        .ai: [
            .init(name: "Microsoft", affinities: [.sp500]),
            .init(name: "Google", affinities: [.sp500]),
            .init(name: "Meta", affinities: [.sp500]),
            .init(name: "NVIDIA", affinities: [.sp500, .nikkei]),
            .init(name: "Amazon", affinities: [.sp500]),
            .init(name: "OpenAI Related", affinities: [.sp500]),
            .init(name: "Apple", affinities: [.sp500]),
            .init(name: "Adobe", affinities: [.sp500]),
            .init(name: "Palantir", affinities: [.sp500]),
            .init(name: "Oracle", affinities: [.sp500])
        ],
        .semiconductor: [
            .init(name: "NVIDIA", affinities: [.sp500, .nikkei]),
            .init(name: "TSMC", affinities: [.nikkei, .sp500]),
            .init(name: "Intel", affinities: [.sp500]),
            .init(name: "AMD", affinities: [.sp500]),
            .init(name: "ASML", affinities: [.sp500]),
            .init(name: "Samsung", affinities: [.nikkei]),
            .init(name: "Micron", affinities: [.sp500]),
            .init(name: "Qualcomm", affinities: [.sp500]),
            .init(name: "Broadcom", affinities: [.sp500]),
            .init(name: "Tokyo Electron", affinities: [.nikkei, .topix])
        ],
        .finance: [
            .init(name: "JPMorgan", affinities: [.sp500]),
            .init(name: "Goldman Sachs", affinities: [.sp500]),
            .init(name: "Morgan Stanley", affinities: [.sp500]),
            .init(name: "Mitsubishi UFJ", affinities: [.topix, .nikkei]),
            .init(name: "Nomura", affinities: [.topix]),
            .init(name: "SBI", affinities: [.topix]),
            .init(name: "BlackRock", affinities: [.sp500]),
            .init(name: "Citigroup", affinities: [.sp500]),
            .init(name: "SMFG", affinities: [.topix]),
            .init(name: "Mizuho", affinities: [.topix])
        ],
        .geopolitics: [
            .init(name: "ExxonMobil", affinities: [.sp500, .usdjpy]),
            .init(name: "Chevron", affinities: [.sp500, .usdjpy]),
            .init(name: "Lockheed Martin", affinities: [.sp500]),
            .init(name: "Northrop Grumman", affinities: [.sp500]),
            .init(name: "Raytheon", affinities: [.sp500]),
            .init(name: "BP", affinities: [.usdjpy]),
            .init(name: "Shell", affinities: [.usdjpy]),
            .init(name: "TotalEnergies", affinities: [.usdjpy]),
            .init(name: "Boeing", affinities: [.sp500]),
            .init(name: "General Dynamics", affinities: [.sp500])
        ],
        .energy: [
            .init(name: "ExxonMobil", affinities: [.sp500, .usdjpy]),
            .init(name: "Chevron", affinities: [.sp500, .usdjpy]),
            .init(name: "Shell", affinities: [.usdjpy]),
            .init(name: "BP", affinities: [.usdjpy]),
            .init(name: "Saudi Aramco", affinities: [.usdjpy]),
            .init(name: "TotalEnergies", affinities: [.usdjpy]),
            .init(name: "EOG", affinities: [.sp500]),
            .init(name: "ConocoPhillips", affinities: [.sp500]),
            .init(name: "NextEra", affinities: [.sp500]),
            .init(name: "ENEOS", affinities: [.nikkei, .topix])
        ],
        .consumer: [
            .init(name: "Walmart", affinities: [.sp500]),
            .init(name: "Costco", affinities: [.sp500]),
            .init(name: "McDonald's", affinities: [.sp500]),
            .init(name: "Coca-Cola", affinities: [.sp500]),
            .init(name: "P&G", affinities: [.sp500]),
            .init(name: "Fast Retailing", affinities: [.nikkei, .topix]),
            .init(name: "Seven & i", affinities: [.topix, .nikkei]),
            .init(name: "Amazon", affinities: [.sp500]),
            .init(name: "Sony", affinities: [.nikkei]),
            .init(name: "Nike", affinities: [.sp500])
        ],
        .realEstate: [
            .init(name: "Mitsui Fudosan", affinities: [.topix, .nikkei]),
            .init(name: "Mitsubishi Estate", affinities: [.topix, .nikkei]),
            .init(name: "Sumitomo Realty", affinities: [.topix]),
            .init(name: "CBRE", affinities: [.sp500]),
            .init(name: "Prologis", affinities: [.sp500]),
            .init(name: "Zillow", affinities: [.sp500]),
            .init(name: "Tokyu Fudosan", affinities: [.topix]),
            .init(name: "Hulic", affinities: [.topix]),
            .init(name: "Open House", affinities: [.topix]),
            .init(name: "Nomura Real Estate", affinities: [.topix])
        ],
        .pharma: [
            .init(name: "Pfizer", affinities: [.sp500]),
            .init(name: "Moderna", affinities: [.sp500]),
            .init(name: "Eli Lilly", affinities: [.sp500]),
            .init(name: "Johnson & Johnson", affinities: [.sp500]),
            .init(name: "Roche", affinities: [.sp500]),
            .init(name: "Novartis", affinities: [.sp500]),
            .init(name: "AstraZeneca", affinities: [.sp500]),
            .init(name: "Takeda", affinities: [.nikkei, .topix]),
            .init(name: "Chugai", affinities: [.topix]),
            .init(name: "Merck", affinities: [.sp500])
        ],
        .ev: [
            .init(name: "Tesla", affinities: [.sp500]),
            .init(name: "BYD", affinities: [.nikkei]),
            .init(name: "Toyota", affinities: [.nikkei, .topix]),
            .init(name: "NIO", affinities: [.sp500]),
            .init(name: "XPeng", affinities: [.sp500]),
            .init(name: "Rivian", affinities: [.sp500]),
            .init(name: "Lucid", affinities: [.sp500]),
            .init(name: "Panasonic", affinities: [.nikkei]),
            .init(name: "CATL", affinities: [.nikkei]),
            .init(name: "Hyundai", affinities: [.nikkei])
        ],
        .spaceDefense: [
            .init(name: "Lockheed Martin", affinities: [.sp500]),
            .init(name: "Northrop Grumman", affinities: [.sp500]),
            .init(name: "Raytheon", affinities: [.sp500]),
            .init(name: "Boeing", affinities: [.sp500]),
            .init(name: "General Dynamics", affinities: [.sp500]),
            .init(name: "BAE Systems", affinities: [.sp500]),
            .init(name: "L3Harris", affinities: [.sp500]),
            .init(name: "Palantir", affinities: [.sp500]),
            .init(name: "Mitsubishi Heavy", affinities: [.nikkei, .topix]),
            .init(name: "IHI", affinities: [.topix])
        ]
    ]
}
