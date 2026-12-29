// ============================================================
// Dashboard State
// ============================================================

let currentSummary = [];
let currentFilters = {};
let requestVersion = 0;

const API_BASE = "/api/admin";

const filterIds = [
    "startDate",
    "endDate",
    "gender",
    "ageGroup",
    "productType",
    "status",
    "groupBy",
    "sortBy",
    "sortDirection"
];

const groupLabels = {
    overall: "Overall",
    product_type: "Product Type",
    product: "Product",
    gender: "Gender",
    age_group: "Age Group",
    month: "Month",
    member: "Member"
};

const metricLabels = {
    totalRevenue: "Revenue / Order Value",
    totalOrders: "Total Orders",
    totalQuantity: "Units Sold",
    uniqueCustomers: "Unique Customers",
    uniqueProducts: "Unique Products",
    averageOrderValue: "Average Order Value"
};

const numberFormatter = new Intl.NumberFormat("en-SG");

const currencyFormatter = new Intl.NumberFormat("en-SG", {
    style: "currency",
    currency: "SGD",
    currencyDisplay: "narrowSymbol",
    minimumFractionDigits: 2,
    maximumFractionDigits: 2
});

// ============================================================
// Initialization
// ============================================================

document.addEventListener("DOMContentLoaded", async () => {

    const token = localStorage.getItem("token");
    const role = localStorage.getItem("role");

    if (!token) {
        window.location.href = "/auth/login";
        return;
    }

    // Client-side navigation check only.
    // Actual authorization is enforced by the backend.

    if (Number(role) !== 1) {
        window.location.href = "/product/retrieve";
        return;
    }

    document.getElementById("navUsername").textContent =
        localStorage.getItem("username") || "Admin";

    bindEvents();

    try {

        setLoading(true);

        await loadFilterOptions();

        await loadDashboard();

    } catch (error) {

        showMessage(error.message, "error");

    } finally {

        setLoading(false);

    }

});

// ============================================================
// Event Listeners
// ============================================================

function bindEvents() {

    document.getElementById("filterForm")
        .addEventListener("submit", async event => {

            event.preventDefault();

            await loadDashboard();

        });

    document.getElementById("resetButton")
        .addEventListener("click", async () => {

            document.getElementById("filterForm").reset();

            document.getElementById("chartMetric").value =
                "totalRevenue";

            await loadDashboard();

        });

    document.getElementById("chartMetric")
        .addEventListener("change", renderChart);

    document.getElementById("exportButton")
        .addEventListener("click", exportCSV);

    document.getElementById("logoutButton")
        .addEventListener("click", logout);

}

// ============================================================
// API Request Helper
// ============================================================

async function apiRequest(endpoint, params = {}) {

    const searchParams = new URLSearchParams();

    Object.entries(params).forEach(([key, value]) => {

        if (value !== null &&
            value !== undefined &&
            value !== "") {

            searchParams.set(key, value);

        }

    });

    const queryString = searchParams.toString();

    const url = API_BASE + endpoint +
        (queryString ? `?${queryString}` : "");

    const response = await fetch(url, {

        method: "GET",

        headers: {
            Authorization:
                `Bearer ${localStorage.getItem("token")}`
        }

    });

    const data = await response.json();

    if (response.status === 401) {

        localStorage.clear();

        window.location.href = "/auth/login";

        throw new Error(
            "Your session has expired. Please log in again."
        );

    }

    if (response.status === 403) {

        throw new Error(
            data.message || "Access denied."
        );

    }

    if (!response.ok || !data.success) {

        throw new Error(
            data.message || "Failed to retrieve dashboard data."
        );

    }

    return data;

}

// ============================================================
// Dynamic Filter Options
// ============================================================

async function loadFilterOptions() {

    const [genderResponse, productResponse] =
        await Promise.all([

            apiRequest("/sales-summary", {
                groupBy: "gender",
                status: "ALL",
                sortBy: "group_name",
                sortDirection: "ASC"
            }),

            apiRequest("/sales-summary", {
                groupBy: "product_type",
                status: "ALL",
                sortBy: "group_name",
                sortDirection: "ASC"
            })

        ]);

    populateSelect(
        "gender",
        genderResponse.data,
        "All genders"
    );

    populateSelect(
        "productType",
        productResponse.data,
        "All product types"
    );

}

function populateSelect(id, rows, defaultLabel) {

    const select = document.getElementById(id);

    select.replaceChildren();

    const defaultOption = document.createElement("option");

    defaultOption.value = "";
    defaultOption.textContent = defaultLabel;

    select.appendChild(defaultOption);

    const values = new Set(
        rows.map(row => row.groupName)
    );

    values.forEach(value => {

        // "Unknown" may represent a NULL database value,
        // rather than an actual filter value.

        if (!value || value === "Unknown") {
            return;
        }

        const option = document.createElement("option");

        option.value = value;
        option.textContent = value;

        select.appendChild(option);

    });

}

// ============================================================
// Read Selected Filters
// ============================================================

function getFilters() {

    const filters = {};

    filterIds.forEach(id => {

        const value = document.getElementById(id).value;

        if (value !== "") {
            filters[id] = value;
        }

    });

    return filters;

}

// ============================================================
// Load Dashboard
// ============================================================

async function loadDashboard() {

    const version = ++requestVersion;

    const filters = getFilters();

    setLoading(true);

    showMessage("Loading sales data...", "info");

    try {

        const response = await apiRequest(
            "/sales-dashboard",
            filters
        );

        // Ignore outdated responses.

        if (version !== requestVersion) {
            return;
        }

        currentSummary = response.data.summary;

        currentFilters = response.filters || filters;

        renderKpi(response.data.kpi);

        renderActiveFilters();

        renderSummaryTable();

        renderChart();

        updateRevenueLabels();

        document.getElementById("lastUpdated").textContent =
            "Updated: " + new Date().toLocaleString("en-SG");

        if (currentSummary.length === 0) {

            showMessage(
                "No sales records match the selected filters.",
                "info"
            );

        } else {

            hideMessage();

        }

    } catch (error) {

        if (version !== requestVersion) {
            return;
        }

        currentSummary = [];
        currentFilters = {};

        renderKpi({});

        renderActiveFilters();

        renderSummaryTable();

        renderChart();

        updateRevenueLabels();

        document.getElementById("lastUpdated").textContent = "";

        showMessage(error.message, "error");

    } finally {

        if (version === requestVersion) {

            setLoading(false);

        }

    }

}

// ============================================================
// KPI Rendering
// ============================================================

function renderKpi(kpi) {

    setText(
        "totalRevenue",
        formatCurrency(kpi.totalRevenue)
    );

    setText(
        "totalOrders",
        formatNumber(kpi.totalOrders)
    );

    setText(
        "uniqueCustomers",
        formatNumber(kpi.uniqueCustomers)
    );

    setText(
        "uniqueProducts",
        formatNumber(kpi.uniqueProducts)
    );

    setText(
        "totalQuantity",
        formatNumber(kpi.totalQuantity)
    );

    setText(
        "averageOrderValue",
        formatCurrency(kpi.averageOrderValue)
    );

}

// ============================================================
// Revenue Labels
// ============================================================

function updateRevenueLabels() {

    const completedOnly =
        currentFilters.status === "COMPLETED";

    setText(
        "revenueLabel",
        completedOnly
            ? "Total Revenue"
            : "Estimated Order Value"
    );

    setText(
        "revenueHeading",
        completedOnly
            ? "Revenue"
            : "Estimated Value"
    );

    const baseNote =
        "Values are calculated using current product prices. " +
        "Average order value is based on matching order items.";

    setText(
        "revenueNote",
        completedOnly
            ? baseNote
            : "Non-completed orders are included. " +
              "Displayed amounts are not realized revenue. " +
              baseNote
    );

}

// ============================================================
// Applied Filters
// ============================================================

function renderActiveFilters() {

    const container =
        document.getElementById("activeFilters");

    container.replaceChildren();

    const labels = {

        startDate: "From",
        endDate: "To",
        gender: "Gender",
        ageGroup: "Age Group",
        productType: "Product Type",
        status: "Status",
        groupBy: "Group By",
        sortBy: "Sort By",
        sortDirection: "Direction"

    };

    Object.entries(currentFilters)
        .forEach(([key, value]) => {

            if (!labels[key] ||
                value === null ||
                value === "") {

                return;

            }

            const chip = document.createElement("span");

            chip.className = "filter-chip";

            const displayValue =
                key === "groupBy"
                    ? groupLabels[value] || value
                    : String(value).replace(/_/g, " ");

            chip.textContent =
                `${labels[key]}: ${displayValue}`;

            container.appendChild(chip);

        });

}

// ============================================================
// Summary Table
// ============================================================

function renderSummaryTable() {

    const tbody =
        document.getElementById("summaryBody");

    tbody.replaceChildren();

    setText(
        "groupHeading",
        groupLabels[currentFilters.groupBy] || "Group"
    );

    setText(
        "resultCount",
        `${currentSummary.length} group(s) found`
    );

    if (currentSummary.length === 0) {

        const row = document.createElement("tr");

        const cell = document.createElement("td");

        cell.colSpan = 8;
        cell.className = "empty-state";
        cell.textContent = "No sales data available.";

        row.appendChild(cell);
        tbody.appendChild(row);

        return;

    }

    currentSummary.forEach(item => {

        const row = document.createElement("tr");

        const values = [

            item.groupName,

            formatNumber(item.totalOrders),

            formatNumber(item.uniqueCustomers),

            formatNumber(item.uniqueProducts),

            formatNumber(item.totalQuantity),

            formatCurrency(item.totalRevenue),

            formatCurrency(item.averageOrderValue),

            formatDate(item.latestOrderDate)

        ];

        values.forEach(value => {

            const cell = document.createElement("td");

            cell.textContent = value ?? "";

            row.appendChild(cell);

        });

        tbody.appendChild(row);

    });

}

// ============================================================
// Sales Chart
// ============================================================

function renderChart() {

    const container =
        document.getElementById("salesChart");

    container.replaceChildren();

    const metric =
        document.getElementById("chartMetric").value;

    const group =
        groupLabels[currentFilters.groupBy] || "Group";

    // Limit visualization to 15 groups.
    // The complete dataset remains available in the table.

    const chartData = currentSummary.slice(0, 15);

    setText(
        "chartDescription",

        `${metricLabels[metric]} by ${group} · ` +

        `Showing ${chartData.length} of ` +

        `${currentSummary.length} groups in table order`
    );

    if (chartData.length === 0) {

        const empty = document.createElement("p");

        empty.className = "empty-state";

        empty.textContent = "No data available for visualization.";

        container.appendChild(empty);

        return;

    }

    const maximum = Math.max(

        0,

        ...chartData.map(item =>
            toNumber(item[metric])
        )

    );

    chartData.forEach(item => {

        const value = toNumber(item[metric]);

        const percentage = maximum > 0

            ? Math.max(0, value / maximum * 100)

            : 0;

        const row = document.createElement("div");

        row.className = "chart-row";

        const label = document.createElement("span");

        label.className = "chart-label";
        label.textContent = item.groupName;

        const track = document.createElement("div");

        track.className = "chart-track";

        const bar = document.createElement("div");

        bar.className = "chart-bar";

        bar.style.width =
            `${Math.min(percentage, 100)}%`;

        track.appendChild(bar);

        const valueLabel =
            document.createElement("span");

        valueLabel.className = "chart-value";

        valueLabel.textContent =

            metric === "totalRevenue" ||
            metric === "averageOrderValue"

                ? formatCurrency(value)

                : formatNumber(value);

        row.append(label, track, valueLabel);

        container.appendChild(row);

    });

}

// ============================================================
// CSV Export
// ============================================================

function escapeCSV(value) {

    let text = String(value ?? "");

    // Prevent spreadsheet formula injection
    // when user-controlled text is exported.

    if (
        typeof value === "string" &&
        /^[\s]*[=+\-@]/.test(text)
    ) {

        text = "'" + text;

    }

    return `"${text.replace(/"/g, '""')}"`;

}

function exportCSV() {

    if (currentSummary.length === 0) {

        showMessage(
            "There is no sales data to export.",
            "info"
        );

        return;

    }

    const completedOnly =
        currentFilters.status === "COMPLETED";

    const headers = [

        groupLabels[currentFilters.groupBy] || "Group",

        "Total Orders",

        "Unique Customers",

        "Unique Products",

        "Total Quantity",

        completedOnly
            ? "Total Revenue (SGD)"
            : "Estimated Order Value (SGD)",

        "Average Order Value (SGD)",

        "Latest Order Date"

    ];

    const rows = currentSummary.map(item => [

        item.groupName,

        toNumber(item.totalOrders),

        toNumber(item.uniqueCustomers),

        toNumber(item.uniqueProducts),

        toNumber(item.totalQuantity),

        toNumber(item.totalRevenue),

        toNumber(item.averageOrderValue),

        formatDate(item.latestOrderDate)

    ]);

    const csvContent = [headers, ...rows]

        .map(row => row.map(escapeCSV).join(","))

        .join("\r\n");

    // UTF-8 BOM improves Excel compatibility.

    const blob = new Blob(

        ["\uFEFF", csvContent],

        { type: "text/csv;charset=utf-8;" }

    );

    const url = URL.createObjectURL(blob);

    const link = document.createElement("a");

    const date = new Date()
        .toISOString()
        .slice(0, 10);

    link.href = url;

    link.download =
        `sales_summary_${currentFilters.groupBy || "all"}_${date}.csv`;

    document.body.appendChild(link);

    link.click();

    link.remove();

    setTimeout(() => URL.revokeObjectURL(url), 1000);

    showMessage(
        "Sales summary exported successfully.",
        "success"
    );

}

// ============================================================
// Formatting Helpers
// ============================================================

function toNumber(value) {

    const number = Number(value);

    return Number.isFinite(number) ? number : 0;

}

function formatNumber(value) {

    return numberFormatter.format(
        toNumber(value)
    );

}

function formatCurrency(value) {

    return currencyFormatter.format(
        toNumber(value)
    );

}

function formatDate(value) {

    if (!value) {
        return "";
    }

    // Preserve the database calendar date
    // instead of shifting it through browser time zones.

    const text = String(value);

    const match = text.match(/^\d{4}-\d{2}-\d{2}/);

    return match ? match[0] : text;

}

function setText(id, value) {

    document.getElementById(id).textContent = value;

}

// ============================================================
// UI State
// ============================================================

function setLoading(loading) {

    document.getElementById("applyButton").disabled =
        loading;

    document.getElementById("resetButton").disabled =
        loading;

    document.getElementById("exportButton").disabled =

        loading || currentSummary.length === 0;

    document.getElementById("applyButton").textContent =

        loading ? "Loading..." : "Apply Filters";

    filterIds.forEach(id => {

        document.getElementById(id).disabled = loading;

    });

}

function showMessage(message, type = "info") {

    const element = document.getElementById("message");

    element.className = `message ${type}`;

    element.textContent = message;

}

function hideMessage() {

    const element = document.getElementById("message");

    element.className = "message hidden";

    element.textContent = "";

}

function logout() {

    localStorage.clear();

    window.location.href = "/auth/login";

}