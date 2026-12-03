// Installs once; an ordinary repeat must preserve the same verified job.
Id first=P09_ReviewSchedule.installDaily();
Id repeated=P09_ReviewSchedule.installDaily();
System.assertEquals(first,repeated,'La instalación repetida debe conservar el trabajo.');
System.debug('P09: planificación diaria verificada '+first);
