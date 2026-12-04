package com.teamfinder.auth;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.LocalDate;

@Component
public class DailyEmailQuota {
    private final int dailyLimit;
    private final Clock clock;
    private LocalDate currentDay;
    private int sentToday;

    @Autowired
    public DailyEmailQuota(@Value("${app.mail.daily-limit:100}") int dailyLimit) {
        this(dailyLimit, Clock.systemUTC());
    }

    DailyEmailQuota(int dailyLimit, Clock clock) {
        this.dailyLimit = Math.max(1, dailyLimit);
        this.clock = clock;
        this.currentDay = LocalDate.now(clock);
        this.sentToday = 0;
    }

    public synchronized boolean tryAcquire() {
        rolloverIfNeeded();
        if (sentToday >= dailyLimit) {
            return false;
        }
        sentToday++;
        return true;
    }

    public synchronized void release() {
        rolloverIfNeeded();
        if (sentToday > 0) {
            sentToday--;
        }
    }

    public synchronized void reset() {
        this.currentDay = LocalDate.now(clock);
        this.sentToday = 0;
    }

    private void rolloverIfNeeded() {
        var today = LocalDate.now(clock);
        if (!today.equals(currentDay)) {
            currentDay = today;
            sentToday = 0;
        }
    }
}
