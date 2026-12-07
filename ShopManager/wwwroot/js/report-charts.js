// Enterprise Chart.js Interop for Nadeem Traders Reports
// Premium BI Charts with center metrics, dual-axis combos, and smooth gradients
window.shopCharts = window.shopCharts || {};

(function () {
    const formatRs = (val) => {
        if (val === null || val === undefined) return 'Rs. 0';
        return 'Rs. ' + Math.round(Number(val)).toLocaleString('en-PK');
    };

    const formatShort = (val) => {
        const num = Number(val) || 0;
        if (num >= 1000000) return (num / 1000000).toFixed(2) + 'M';
        if (num >= 1000) return (num / 1000).toFixed(0) + 'k';
        return Math.round(num).toString();
    };

    const destroyChart = (id) => {
        if (window.shopCharts[id]) {
            try {
                window.shopCharts[id].destroy();
            } catch (e) {
                console.warn('Error destroying chart', id, e);
            }
            delete window.shopCharts[id];
        }
    };

    const getCanvas = (id) => {
        const el = document.getElementById(id);
        if (!el) return null;
        destroyChart(id);
        return el;
    };

    const baseFont = {
        family: "Inter, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif",
        size: 11
    };

    // Center Text Plugin for Donut Charts
    const centerTextPlugin = {
        id: 'centerTextPlugin',
        afterDraw: function (chart) {
            const pluginOpts = chart.config.options?.plugins?.centerMetric;
            if (!pluginOpts || !pluginOpts.display) return;

            const ctx = chart.ctx;
            const chartArea = chart.chartArea;
            if (!chartArea) return;

            const centerX = (chartArea.left + chartArea.right) / 2;
            const centerY = (chartArea.top + chartArea.bottom) / 2;

            ctx.save();
            ctx.textAlign = 'center';
            ctx.textBaseline = 'middle';

            // Top Title Line
            if (pluginOpts.title) {
                ctx.font = '600 10px Inter, sans-serif';
                ctx.fillStyle = '#64748b';
                ctx.fillText(pluginOpts.title.toUpperCase(), centerX, centerY - 18);
            }

            // Main Primary Metric Value
            if (pluginOpts.value) {
                ctx.font = '700 17px Inter, monospace, sans-serif';
                ctx.fillStyle = pluginOpts.valueColor || '#0f172a';
                ctx.fillText(pluginOpts.value, centerX, centerY + (pluginOpts.title ? (pluginOpts.subtitle ? 2 : 5) : 0));
            }

            // Subtitle Line
            if (pluginOpts.subtitle) {
                ctx.font = '600 11px Inter, sans-serif';
                ctx.fillStyle = pluginOpts.subtitleColor || '#059669';
                ctx.fillText(pluginOpts.subtitle, centerX, centerY + 22);
            }

            ctx.restore();
        }
    };

    // Register Plugin globally
    if (window.Chart && !window.Chart.registry.plugins.get('centerTextPlugin')) {
        Chart.register(centerTextPlugin);
    }

    window.ReportCharts = {
        destroyAll: function () {
            Object.keys(window.shopCharts).forEach(id => destroyChart(id));
        },

        // 1. Executive Summary: Revenue & Profit Allocation Doughnut
        renderRevenueDistributionChart: function (canvasId, cogs, expenses, netProfit) {
            const canvas = getCanvas(canvasId);
            if (!canvas) return;

            const ctx = canvas.getContext('2d');
            const total = cogs + expenses + Math.max(0, netProfit);
            const netMarginPct = total > 0 ? ((netProfit / total) * 100).toFixed(1) : '0';

            window.shopCharts[canvasId] = new Chart(ctx, {
                type: 'doughnut',
                data: {
                    labels: ['Inward Factory Cost (COGS)', 'Shop Operating Expenses', 'Retained Net Profit'],
                    datasets: [{
                        data: [cogs, expenses, Math.max(0, netProfit)],
                        backgroundColor: ['#475569', '#f43f5e', '#10b981'],
                        hoverBackgroundColor: ['#334155', '#e11d48', '#059669'],
                        borderWidth: 3,
                        borderColor: '#ffffff',
                        spacing: 2,
                        hoverOffset: 6
                    }]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    cutout: '74%',
                    animation: { duration: 600, easing: 'easeOutQuart' },
                    plugins: {
                        centerMetric: {
                            display: true,
                            title: 'Net Profit',
                            value: formatRs(netProfit),
                            valueColor: netProfit >= 0 ? '#0f172a' : '#e11d48',
                            subtitle: `${netMarginPct}% Margin`,
                            subtitleColor: netProfit >= 0 ? '#059669' : '#e11d48'
                        },
                        legend: {
                            position: 'bottom',
                            labels: {
                                boxWidth: 10,
                                boxHeight: 10,
                                padding: 14,
                                font: { ...baseFont, weight: '500' },
                                color: '#334155'
                            }
                        },
                        tooltip: {
                            backgroundColor: '#0f172a',
                            titleColor: '#ffffff',
                            bodyColor: '#cbd5e1',
                            padding: 12,
                            cornerRadius: 8,
                            boxPadding: 4,
                            callbacks: {
                                label: function (ctx) {
                                    const val = ctx.raw || 0;
                                    const pct = total > 0 ? ((val / total) * 100).toFixed(1) : 0;
                                    return ` ${ctx.label}: ${formatRs(val)} (${pct}% of turnover)`;
                                }
                            }
                        }
                    }
                }
            });
        },

        // 2. Sales Tab: Dual-Axis Combo Chart (Gradient Revenue Area + Bill Count Bars)
        renderSalesTrendChart: function (canvasId, dateLabels, revenueData, invoiceCounts) {
            const canvas = getCanvas(canvasId);
            if (!canvas) return;

            const ctx = canvas.getContext('2d');
            const gradient = ctx.createLinearGradient(0, 0, 0, 300);
            gradient.addColorStop(0, 'rgba(79, 70, 229, 0.25)');
            gradient.addColorStop(1, 'rgba(79, 70, 229, 0.00)');

            // Compute Average Daily Revenue for benchmark comparison
            const totalRev = revenueData.reduce((a, b) => a + b, 0);
            const avgRev = revenueData.length > 0 ? (totalRev / revenueData.length) : 0;

            window.shopCharts[canvasId] = new Chart(ctx, {
                type: 'bar',
                data: {
                    labels: dateLabels,
                    datasets: [
                        {
                            type: 'line',
                            label: 'Sales Revenue (Rs.)',
                            data: revenueData,
                            yAxisID: 'yRev',
                            borderColor: '#4f46e5',
                            borderWidth: 2.5,
                            backgroundColor: gradient,
                            fill: true,
                            tension: 0.35,
                            pointRadius: dateLabels.length > 20 ? 1.5 : 3.5,
                            pointHoverRadius: 6,
                            pointBackgroundColor: '#4f46e5',
                            pointBorderColor: '#ffffff',
                            pointBorderWidth: 2,
                            order: 1
                        },
                        {
                            type: 'bar',
                            label: 'Invoices Issued',
                            data: invoiceCounts,
                            yAxisID: 'yCount',
                            backgroundColor: 'rgba(148, 163, 184, 0.35)',
                            hoverBackgroundColor: 'rgba(99, 102, 241, 0.55)',
                            borderRadius: { topLeft: 5, topRight: 5 },
                            barPercentage: 0.35,
                            order: 2
                        }
                    ]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    animation: { duration: 650, easing: 'easeOutQuart' },
                    interaction: {
                        mode: 'index',
                        intersect: false
                    },
                    plugins: {
                        legend: {
                            position: 'top',
                            align: 'end',
                            labels: {
                                boxWidth: 10,
                                boxHeight: 10,
                                padding: 12,
                                font: { ...baseFont, weight: '500' },
                                color: '#475569'
                            }
                        },
                        tooltip: {
                            backgroundColor: '#0f172a',
                            titleColor: '#ffffff',
                            bodyColor: '#cbd5e1',
                            padding: 12,
                            cornerRadius: 8,
                            callbacks: {
                                label: function (ctx) {
                                    if (ctx.dataset.yAxisID === 'yRev') {
                                        const diffFromAvg = avgRev > 0 ? (((ctx.raw - avgRev) / avgRev) * 100).toFixed(0) : 0;
                                        const diffSign = diffFromAvg >= 0 ? `+${diffFromAvg}% vs avg` : `${diffFromAvg}% vs avg`;
                                        return ` Revenue: ${formatRs(ctx.raw)} (${diffSign})`;
                                    } else {
                                        return ` Bills Issued: ${ctx.raw} invoices`;
                                    }
                                }
                            }
                        }
                    },
                    scales: {
                        x: {
                            grid: { display: false },
                            ticks: {
                                font: baseFont,
                                maxTicksLimit: 14,
                                color: '#64748b'
                            }
                        },
                        yRev: {
                            type: 'linear',
                            position: 'left',
                            beginAtZero: true,
                            grid: { color: '#f1f5f9' },
                            ticks: {
                                font: baseFont,
                                color: '#64748b',
                                callback: function (v) {
                                    return formatShort(v);
                                }
                            }
                        },
                        yCount: {
                            type: 'linear',
                            position: 'right',
                            beginAtZero: true,
                            grid: { display: false },
                            ticks: {
                                font: baseFont,
                                precision: 0,
                                color: '#94a3b8'
                            }
                        }
                    }
                }
            });
        },

        // 3. Sales Tab: Direct Cash vs New Credit Donut with Center Metric
        renderPaymentSplitChart: function (canvasId, cashAmount, creditAmount) {
            const canvas = getCanvas(canvasId);
            if (!canvas) return;

            const ctx = canvas.getContext('2d');
            const total = (cashAmount || 0) + (creditAmount || 0);
            const cashPct = total > 0 ? ((cashAmount / total) * 100).toFixed(1) : '0';

            window.shopCharts[canvasId] = new Chart(ctx, {
                type: 'doughnut',
                data: {
                    labels: ['Direct Cash / Collected', 'New Credit (Udhaar)'],
                    datasets: [{
                        data: [cashAmount, creditAmount],
                        backgroundColor: ['#10b981', '#f43f5e'],
                        hoverBackgroundColor: ['#059669', '#e11d48'],
                        borderWidth: 3,
                        borderColor: '#ffffff',
                        spacing: 2,
                        hoverOffset: 6
                    }]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    cutout: '74%',
                    animation: { duration: 600, easing: 'easeOutQuart' },
                    plugins: {
                        centerMetric: {
                            display: true,
                            title: 'Cash Ratio',
                            value: `${cashPct}%`,
                            valueColor: '#0f172a',
                            subtitle: `${formatRs(cashAmount)} paid`,
                            subtitleColor: '#059669'
                        },
                        legend: {
                            position: 'bottom',
                            labels: {
                                boxWidth: 10,
                                boxHeight: 10,
                                padding: 12,
                                font: { ...baseFont, weight: '500' },
                                color: '#334155'
                            }
                        },
                        tooltip: {
                            backgroundColor: '#0f172a',
                            titleColor: '#ffffff',
                            bodyColor: '#cbd5e1',
                            padding: 12,
                            cornerRadius: 8,
                            callbacks: {
                                label: function (ctx) {
                                    const val = ctx.raw || 0;
                                    const pct = total > 0 ? ((val / total) * 100).toFixed(1) : 0;
                                    return ` ${ctx.label}: ${formatRs(val)} (${pct}%)`;
                                }
                            }
                        }
                    }
                }
            });
        },

        // 4. NEW: Profitability Tab: Top Margin Contribution Horizontal Bar Chart
        renderProductMarginChart: function (canvasId, productNames, grossProfits, marginsPct, cartonsSold) {
            const canvas = getCanvas(canvasId);
            if (!canvas) return;

            const ctx = canvas.getContext('2d');

            window.shopCharts[canvasId] = new Chart(ctx, {
                type: 'bar',
                data: {
                    labels: productNames,
                    datasets: [{
                        label: 'Gross Profit Contribution (Rs.)',
                        data: grossProfits,
                        backgroundColor: '#10b981',
                        hoverBackgroundColor: '#059669',
                        borderRadius: 6,
                        barPercentage: 0.55
                    }]
                },
                options: {
                    indexAxis: 'y',
                    responsive: true,
                    maintainAspectRatio: false,
                    animation: { duration: 600, easing: 'easeOutQuart' },
                    plugins: {
                        legend: { display: false },
                        tooltip: {
                            backgroundColor: '#0f172a',
                            titleColor: '#ffffff',
                            bodyColor: '#cbd5e1',
                            padding: 12,
                            cornerRadius: 8,
                            callbacks: {
                                label: function (ctx) {
                                    const idx = ctx.dataIndex;
                                    const margin = marginsPct && marginsPct[idx] !== undefined ? `${marginsPct[idx].toFixed(1)}% margin` : '';
                                    const vol = cartonsSold && cartonsSold[idx] !== undefined ? `${cartonsSold[idx].toFixed(1)} ctn sold` : '';
                                    return [
                                        ` Gross Profit: ${formatRs(ctx.raw)}`,
                                        ` Spread: ${margin} • ${vol}`
                                    ];
                                }
                            }
                        }
                    },
                    scales: {
                        x: {
                            beginAtZero: true,
                            grid: { color: '#f1f5f9' },
                            ticks: {
                                font: baseFont,
                                callback: function (v) {
                                    return formatShort(v);
                                }
                            }
                        },
                        y: {
                            grid: { display: false },
                            ticks: {
                                font: { ...baseFont, weight: '500' },
                                color: '#334155'
                            }
                        }
                    }
                }
            });
        },

        // 5. Inventory Tab: Category Stock Valuation Donut with Center Metric
        renderCategoryStockChart: function (canvasId, categoryLabels, categoryAmounts) {
            const canvas = getCanvas(canvasId);
            if (!canvas) return;

            const ctx = canvas.getContext('2d');
            const palette = ['#4f46e5', '#10b981', '#f59e0b', '#06b6d4', '#ec4899', '#8b5cf6', '#64748b'];
            const total = categoryAmounts.reduce((a, b) => a + b, 0);

            window.shopCharts[canvasId] = new Chart(ctx, {
                type: 'doughnut',
                data: {
                    labels: categoryLabels,
                    datasets: [{
                        data: categoryAmounts,
                        backgroundColor: palette.slice(0, categoryLabels.length),
                        borderWidth: 3,
                        borderColor: '#ffffff',
                        spacing: 2,
                        hoverOffset: 6
                    }]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    cutout: '74%',
                    animation: { duration: 600, easing: 'easeOutQuart' },
                    plugins: {
                        centerMetric: {
                            display: true,
                            title: 'Stock Capital',
                            value: formatRs(total),
                            valueColor: '#0f172a',
                            subtitle: `${categoryLabels.length} Categories`,
                            subtitleColor: '#4f46e5'
                        },
                        legend: {
                            position: 'bottom',
                            labels: {
                                boxWidth: 10,
                                boxHeight: 10,
                                padding: 12,
                                font: { ...baseFont, weight: '500' },
                                color: '#334155'
                            }
                        },
                        tooltip: {
                            backgroundColor: '#0f172a',
                            titleColor: '#ffffff',
                            bodyColor: '#cbd5e1',
                            padding: 12,
                            cornerRadius: 8,
                            callbacks: {
                                label: function (ctx) {
                                    const val = ctx.raw || 0;
                                    const pct = total > 0 ? ((val / total) * 100).toFixed(1) : 0;
                                    return ` ${ctx.label}: ${formatRs(val)} (${pct}% of inventory)`;
                                }
                            }
                        }
                    }
                }
            });
        },

        // 6. Customer Aging: Aging Buckets Donut with Center Metric
        renderAgingDoughnutChart: function (canvasId, currentAmt, mediumAmt, overdueAmt) {
            const canvas = getCanvas(canvasId);
            if (!canvas) return;

            const ctx = canvas.getContext('2d');
            const total = currentAmt + mediumAmt + overdueAmt;
            const criticalPct = total > 0 ? ((overdueAmt / total) * 100).toFixed(1) : '0';

            window.shopCharts[canvasId] = new Chart(ctx, {
                type: 'doughnut',
                data: {
                    labels: ['Active Rotation (≤ 7 Days)', 'Medium Credit (8–30 Days)', 'Critical (> 30 Days)'],
                    datasets: [{
                        data: [currentAmt, mediumAmt, overdueAmt],
                        backgroundColor: ['#10b981', '#f59e0b', '#e11d48'],
                        hoverBackgroundColor: ['#059669', '#d97706', '#be123c'],
                        borderWidth: 3,
                        borderColor: '#ffffff',
                        spacing: 2,
                        hoverOffset: 6
                    }]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    cutout: '74%',
                    animation: { duration: 600, easing: 'easeOutQuart' },
                    plugins: {
                        centerMetric: {
                            display: true,
                            title: 'Market Udhaar',
                            value: formatRs(total),
                            valueColor: '#0f172a',
                            subtitle: overdueAmt > 0 ? `${criticalPct}% Critical` : 'Safe Rotation',
                            subtitleColor: overdueAmt > 0 ? '#e11d48' : '#059669'
                        },
                        legend: {
                            position: 'bottom',
                            labels: {
                                boxWidth: 10,
                                boxHeight: 10,
                                padding: 12,
                                font: { ...baseFont, weight: '500' },
                                color: '#334155'
                            }
                        },
                        tooltip: {
                            backgroundColor: '#0f172a',
                            titleColor: '#ffffff',
                            bodyColor: '#cbd5e1',
                            padding: 12,
                            cornerRadius: 8,
                            callbacks: {
                                label: function (ctx) {
                                    const val = ctx.raw || 0;
                                    const pct = total > 0 ? ((val / total) * 100).toFixed(1) : 0;
                                    return ` ${ctx.label}: ${formatRs(val)} (${pct}%)`;
                                }
                            }
                        }
                    }
                }
            });
        },

        // 7. Shop Expenses: Category Breakdown Donut with Center Metric
        renderExpenseCategoriesChart: function (canvasId, categoryLabels, categoryAmounts) {
            const canvas = getCanvas(canvasId);
            if (!canvas) return;

            const ctx = canvas.getContext('2d');
            const palette = [
                '#6366f1', '#f43f5e', '#0ea5e9', '#f59e0b',
                '#10b981', '#8b5cf6', '#f97316', '#64748b',
                '#ec4899', '#14b8a6'
            ];

            const total = categoryAmounts.reduce((a, b) => a + b, 0);

            window.shopCharts[canvasId] = new Chart(ctx, {
                type: 'doughnut',
                data: {
                    labels: categoryLabels,
                    datasets: [{
                        data: categoryAmounts,
                        backgroundColor: palette.slice(0, categoryLabels.length),
                        borderWidth: 3,
                        borderColor: '#ffffff',
                        spacing: 2,
                        hoverOffset: 6
                    }]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    cutout: '72%',
                    animation: { duration: 600, easing: 'easeOutQuart' },
                    plugins: {
                        centerMetric: {
                            display: true,
                            title: 'Total Expenses',
                            value: formatRs(total),
                            valueColor: '#e11d48',
                            subtitle: `${categoryLabels.length} Categories`,
                            subtitleColor: '#64748b'
                        },
                        legend: {
                            position: 'right',
                            labels: {
                                boxWidth: 10,
                                boxHeight: 10,
                                padding: 10,
                                font: { ...baseFont, weight: '500' },
                                color: '#334155'
                            }
                        },
                        tooltip: {
                            backgroundColor: '#0f172a',
                            titleColor: '#ffffff',
                            bodyColor: '#cbd5e1',
                            padding: 12,
                            cornerRadius: 8,
                            callbacks: {
                                label: function (ctx) {
                                    const val = ctx.raw || 0;
                                    const pct = total > 0 ? ((val / total) * 100).toFixed(1) : 0;
                                    return ` ${ctx.label}: ${formatRs(val)} (${pct}% of expenses)`;
                                }
                            }
                        }
                    }
                }
            });
        }
    };
})();
