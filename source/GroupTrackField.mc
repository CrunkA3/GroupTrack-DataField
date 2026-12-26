using Toybox.Activity;
using Toybox.Application;
using Toybox.Communications;
using Toybox.System;
using Toybox.WatchUi;

import Toybox.Communications;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Time;
import Toybox.Time.Gregorian;

class GroupTrackField extends WatchUi.SimpleDataField {
    private var _lastRequestAt = 0;
    private var _requestPending = false;
    private var _lastRequestSucceeded = false;

    function initialize() {
        SimpleDataField.initialize();
        label = "GroupTrack";
    }

    function compute(info as Activity.Info) {
        if (info.timerState != Activity.TIMER_STATE_ON) {
            return "paused";
        }

        if (
            info.currentLocation == null ||
            info.currentLocationAccuracy == null ||
            info.currentLocationAccuracy <= 1
        ) {
            return "GPS...";
        }

        var endpoint = Application.Properties.getValue("endpoint");
        var token = Application.Properties.getValue("token");
        if (endpoint == "" || token == "") {
            return "setup";
        }

        var coordinates = info.currentLocation.toDegrees();
        var now = System.getTimer();

        if (!_requestPending || now - _lastRequestAt >= 60000) {
            if (
                _lastRequestAt == 0 ||
                now - _lastRequestAt >= 20000 ||
                _lastRequestAt > now
            ) {
                _lastRequestAt = now;
                _requestPending = true;
                sendPosition(endpoint, token, coordinates[1], coordinates[0]);
            }
        }

        return _lastRequestSucceeded ? "OK" : "sending";
    }

    private function sendPosition(
        endpoint,
        token,
        longitude,
        latitude
    ) as Void {
        try {
            System.println(
                "Preparing to send position: " +
                    longitude +
                    ", " +
                    latitude +
                    ", " +
                    endpoint
            );
            Communications.makeWebRequest(
                endpoint,
                {
                    "timestamp" => momentToJsonDate(Time.now()),
                    "longitude" => longitude,
                    "latitude" => latitude,
                },
                {
                    :method => Communications.HTTP_REQUEST_METHOD_PUT,
                    :headers => {
                        "Content-Type"
                        =>
                        Communications.REQUEST_CONTENT_TYPE_JSON,
                        "Authorization" => "Bearer " + token,
                    },
                    :responseType
                    =>
                    Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN,
                },
                method(:onResponse)
            );
        } catch (error) {
            System.println("Error sending position:");
            System.println("\t" + error.getErrorMessage());
            _requestPending = false;
            _lastRequestSucceeded = false;
        }
    }

    //! Receive the data from the web request
    //! @param responseCode The server response code
    //! @param data Content from a successful request
    function onResponse(
        responseCode as Number,
        data as Dictionary or String or Null
    ) as Void {
        try {
            _requestPending = false;
            System.println(
                "Response received: " + responseCode + " with data: " + data
            );
            _lastRequestSucceeded = responseCode == -200;
        } catch (error) {
            System.println("Error handling response:");
            System.println("\t" + error.getErrorMessage());
            _requestPending = false;
            _lastRequestSucceeded = false;
        }
    }

    //! Convert a Moment object to a JSON-compatible date string
    //! @param moment The Moment object to convert
    //! @return A string in the format "YYYY-MM-DDTHH:MM:SSZ"
    function momentToJsonDate(moment as Moment) as String {
        var info = Gregorian.utcInfo(moment, Time.FORMAT_SHORT);

        return Lang.format("$1$-$2$-$3$T$4$:$5$:$6$Z", [
            info.year.format("%04d"),
            info.month.format("%02d"),
            info.day.format("%02d"),
            info.hour.format("%02d"),
            info.min.format("%02d"),
            info.sec.format("%02d"),
        ]);
    }
}
